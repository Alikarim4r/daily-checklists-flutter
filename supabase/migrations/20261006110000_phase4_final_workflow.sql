-- Phase 4: final workflow lock, item-scoped returns, controlled reopen, and audit.
-- Submitted rows are decisions-only in CheckView. Correction requires Return.

alter table public.profiles
  add column if not exists can_reopen_approved_inspections boolean not null default false;

alter table public.checklist_inspections
  add column if not exists return_item_indexes integer[] not null default '{}'::integer[],
  add column if not exists reopened_at timestamptz,
  add column if not exists reopened_by uuid,
  add column if not exists reopen_reason text,
  add column if not exists reopen_count integer not null default 0;

create or replace function public.can_reopen_approved_inspections()
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select
    public.is_platform_owner()
    or exists (
      select 1
      from public.profiles profile
      where profile.id = auth.uid()
        and profile.is_active
        and profile.approval_status = 'approved'
        and profile.can_reopen_approved_inspections
    )
$$;

revoke all on function public.can_reopen_approved_inspections()
  from public, anon;
grant execute on function public.can_reopen_approved_inspections()
  to authenticated;

create or replace function public.admin_set_reopen_permission(
  p_user_id uuid,
  p_enabled boolean
)
returns void
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
begin
  if not public.is_platform_owner() then
    raise exception 'only the platform owner can grant reopen permission';
  end if;
  update public.profiles
  set can_reopen_approved_inspections = coalesce(p_enabled, false),
      updated_at = now()
  where id = p_user_id;
  if not found then raise exception 'profile not found'; end if;

  perform public.append_checklist_audit(
    'profile.reopen_permission',
    'profile',
    p_user_id::text,
    null,
    null,
    null,
    jsonb_build_object('enabled', coalesce(p_enabled, false)),
    'approved inspection reopen permission changed',
    '{}'::jsonb
  );
end;
$$;

revoke all on function public.admin_set_reopen_permission(uuid, boolean)
  from public, anon;
grant execute on function public.admin_set_reopen_permission(uuid, boolean)
  to authenticated;

create or replace function public.guard_checklist_inspection_mutation()
returns trigger
language plpgsql
security definer
set search_path = public, storage
set row_security = off
as $$
declare
  v_reopen boolean := coalesce(
    current_setting('app.allow_approved_reopen', true), ''
  ) = 'true';
begin
  if tg_op = 'DELETE' then
    if old.review_status = 'approved' then
      raise exception 'approved inspections are immutable';
    end if;
    return old;
  end if;

  if new.inspection_date > public.current_business_date() then
    raise exception 'future inspection dates are not allowed';
  end if;

  if tg_op = 'UPDATE' then
    if old.review_status = 'approved' then
      if not (
        v_reopen
        and new.review_status = 'returned'
        and new.status = 'draft'
        and new.signature_path is not distinct from old.signature_path
        and new.inspection_date is not distinct from old.inspection_date
      ) then
        raise exception 'approved inspections are immutable';
      end if;
    end if;
    if new.inspection_date is distinct from old.inspection_date
       and not public.is_platform_owner() then
      raise exception 'only the platform owner can change an inspection date';
    end if;
    if public.checklist_stored_evidence_removed(
      old.signature_path,
      new.signature_path,
      ''
    ) then
      raise exception
        'stored signature evidence is part of inspection history and cannot be removed';
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.save_checklist_inspection(
  p_inspection_id uuid,
  p_expected_version bigint,
  p_header jsonb,
  p_items jsonb
)
returns bigint
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_site_id uuid;
  v_status public.checklist_inspection_status;
  v_review_status public.checklist_review_status;
  v_version bigint;
  v_item jsonb;
  v_item_index int;
  v_item_exists boolean;
  v_requested_custom boolean;
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  select i.site_id, i.status, i.review_status, i.version
  into v_site_id, v_status, v_review_status, v_version
  from public.checklist_inspections i
  where i.id = p_inspection_id
  for update;

  if v_site_id is null then
    raise exception 'inspection not found';
  end if;
  if p_expected_version is distinct from v_version then
    raise exception using
      errcode = '40001',
      message = 'inspection was changed by another session; reload and retry';
  end if;
  if v_review_status = 'approved' then
    raise exception 'approved inspections are immutable';
  end if;
  if not (
    v_status = 'draft'
    and v_review_status in ('draft', 'returned')
    and public.can_write_site(v_site_id)
  ) then
    raise exception 'submitted and terminal inspections are read-only; return the inspection for correction first';
  end if;
  if jsonb_typeof(p_header) is distinct from 'object'
     or jsonb_typeof(p_items) is distinct from 'array'
     or jsonb_array_length(p_items) = 0 then
    raise exception 'invalid inspection payload';
  end if;

  update public.checklist_inspections
  set
    inspector_name = case
      when p_header ? 'inspector_name'
        then coalesce(p_header->>'inspector_name', '')
      else inspector_name
    end,
    inspection_time = case
      when p_header ? 'inspection_time'
        then coalesce(p_header->>'inspection_time', '')
      else inspection_time
    end,
    floor_label = case
      when p_header ? 'floor_label'
        then coalesce(nullif(p_header->>'floor_label', ''), 'ALL')
      else floor_label
    end,
    signature_path = case
      when p_header ? 'signature_path'
        then nullif(p_header->>'signature_path', '')
      else signature_path
    end
  where id = p_inspection_id;

  for v_item in select value from jsonb_array_elements(p_items) loop
    v_item_index := nullif(v_item->>'item_index', '')::int;
    if v_item_index is null or v_item_index < 1 then
      raise exception 'invalid checklist item index';
    end if;
    select exists (
      select 1
      from public.checklist_inspection_items existing
      where existing.inspection_id = p_inspection_id
        and existing.item_index = v_item_index
    ) into v_item_exists;
    v_requested_custom := coalesce((v_item->>'is_custom')::boolean, false);
    if not v_item_exists and (
      not v_requested_custom or not public.can_manage_site(v_site_id)
    ) then
      raise exception 'only site managers can add custom inspection items';
    end if;

    insert into public.checklist_inspection_items (
      inspection_id,
      item_index,
      description,
      description_ar,
      response,
      actions_taken,
      image_path,
      issue_image_path,
      fix_image_path,
      default_answer,
      is_custom,
      overdue_after_days
    )
    values (
      p_inspection_id,
      v_item_index,
      coalesce(nullif(trim(v_item->>'description'), ''), 'Item ' || v_item_index),
      nullif(trim(v_item->>'description_ar'), ''),
      nullif(v_item->>'response', '')::public.checklist_response,
      coalesce(v_item->>'actions_taken', ''),
      nullif(v_item->>'image_path', ''),
      nullif(v_item->>'issue_image_path', ''),
      nullif(v_item->>'fix_image_path', ''),
      case upper(coalesce(v_item->>'default_answer', 'Y'))
        when 'N' then 'N'
        else 'Y'
      end,
      coalesce((v_item->>'is_custom')::boolean, false),
      greatest(0, coalesce((v_item->>'overdue_after_days')::int, 3))
    )
    on conflict (inspection_id, item_index) do update set
      description = public.checklist_inspection_items.description,
      description_ar = public.checklist_inspection_items.description_ar,
      response = excluded.response,
      actions_taken = excluded.actions_taken,
      image_path = excluded.image_path,
      issue_image_path = excluded.issue_image_path,
      fix_image_path = excluded.fix_image_path,
      default_answer = public.checklist_inspection_items.default_answer,
      overdue_after_days = public.checklist_inspection_items.overdue_after_days;
  end loop;

  update public.checklist_inspections
  set version = version + 1
  where id = p_inspection_id
  returning version into v_version;

  return v_version;
end;
$$;

revoke all on function public.save_checklist_inspection(
  uuid, bigint, jsonb, jsonb
) from public;
grant execute on function public.save_checklist_inspection(
  uuid, bigint, jsonb, jsonb
) to authenticated;


create or replace function public.manager_return_checklist_inspection(
  p_inspection_id uuid,
  p_expected_version bigint,
  p_reason text,
  p_item_indexes integer[]
)
returns bigint
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_site_id uuid;
  v_version bigint;
  v_review_status public.checklist_review_status;
  v_indexes integer[];
  v_missing integer;
begin
  if nullif(trim(p_reason), '') is null then
    raise exception 'a reason is required to return an inspection';
  end if;

  select array_agg(distinct value order by value)
  into v_indexes
  from unnest(coalesce(p_item_indexes, '{}'::integer[])) value
  where value is not null and value > 0;

  if coalesce(array_length(v_indexes, 1), 0) = 0 then
    raise exception 'select at least one checklist item to return';
  end if;

  select inspection.site_id, inspection.version, inspection.review_status
  into v_site_id, v_version, v_review_status
  from public.checklist_inspections inspection
  where inspection.id = p_inspection_id
  for update;

  if v_site_id is null then raise exception 'inspection not found'; end if;
  if p_expected_version is distinct from v_version then
    raise exception using errcode = '40001',
      message = 'inspection was changed by another session; reload and retry';
  end if;
  if v_review_status <> 'submitted' then
    raise exception 'only a submitted inspection can be returned';
  end if;
  if not public.can_manage_site(v_site_id) then
    raise exception 'not allowed to return this inspection';
  end if;

  select value into v_missing
  from unnest(v_indexes) value
  where not exists (
    select 1
    from public.checklist_inspection_items item
    where item.inspection_id = p_inspection_id
      and item.item_index = value
  )
  limit 1;
  if v_missing is not null then
    raise exception 'returned checklist item % does not exist', v_missing;
  end if;

  perform set_config('app.audit_reason', trim(p_reason), true);
  update public.checklist_inspections
  set status = 'draft',
      review_status = 'returned',
      return_item_indexes = v_indexes,
      workflow_note = trim(p_reason),
      workflow_changed_at = now(),
      workflow_changed_by = auth.uid(),
      version = version + 1
  where id = p_inspection_id
  returning version into v_version;

  return v_version;
end;
$$;

revoke all on function public.manager_return_checklist_inspection(
  uuid, bigint, text, integer[]
) from public, anon;
grant execute on function public.manager_return_checklist_inspection(
  uuid, bigint, text, integer[]
) to authenticated;

create or replace function public.manager_return_checklist_inspection(
  p_inspection_id uuid,
  p_expected_version bigint,
  p_reason text
)
returns bigint
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_indexes integer[];
begin
  select array_agg(item.item_index order by item.item_index)
  into v_indexes
  from public.checklist_inspection_items item
  where item.inspection_id = p_inspection_id
    and item.response is not null
    and item.response <> 'NA'
    and (
      (item.default_answer = 'Y' and item.response <> 'Y')
      or (item.default_answer = 'N' and item.response <> 'N')
    );

  if coalesce(array_length(v_indexes, 1), 0) = 0 then
    select array_agg(item.item_index order by item.item_index)
    into v_indexes
    from public.checklist_inspection_items item
    where item.inspection_id = p_inspection_id;
  end if;

  return public.manager_return_checklist_inspection(
    p_inspection_id, p_expected_version, p_reason, v_indexes
  );
end;
$$;

revoke all on function public.manager_return_checklist_inspection(
  uuid, bigint, text
) from public, anon;
grant execute on function public.manager_return_checklist_inspection(
  uuid, bigint, text
) to authenticated;

create or replace function public.clear_return_feedback_on_submit()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
begin
  if new.review_status = 'submitted'
     and old.review_status = 'returned' then
    new.return_item_indexes := '{}'::integer[];
  end if;
  return new;
end;
$$;

revoke all on function public.clear_return_feedback_on_submit()
  from public, anon, authenticated;

drop trigger if exists checklist_inspections_clear_return_feedback
  on public.checklist_inspections;
create trigger checklist_inspections_clear_return_feedback
  before update of review_status on public.checklist_inspections
  for each row execute function public.clear_return_feedback_on_submit();

create or replace function public.reopen_approved_checklist_inspection(
  p_inspection_id uuid,
  p_expected_version bigint,
  p_reason text
)
returns bigint
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_site_id uuid;
  v_org_id uuid;
  v_version bigint;
  v_review_status public.checklist_review_status;
  v_indexes integer[];
  v_old jsonb;
begin
  if auth.uid() is null then raise exception 'not authenticated'; end if;
  if not public.can_reopen_approved_inspections() then
    raise exception 'special reopen permission is required';
  end if;
  if nullif(trim(p_reason), '') is null then
    raise exception 'a reason is required to reopen an approved inspection';
  end if;

  select inspection.site_id,
         site.organization_id,
         inspection.version,
         inspection.review_status,
         jsonb_build_object(
           'status', inspection.status,
           'review_status', inspection.review_status,
           'approved_at', inspection.approved_at,
           'approved_by', inspection.approved_by,
           'reopen_count', inspection.reopen_count
         )
  into v_site_id, v_org_id, v_version, v_review_status, v_old
  from public.checklist_inspections inspection
  join public.sites site on site.id = inspection.site_id
  where inspection.id = p_inspection_id
  for update of inspection;

  if v_site_id is null then raise exception 'inspection not found'; end if;
  if p_expected_version is distinct from v_version then
    raise exception using errcode = '40001',
      message = 'inspection was changed by another session; reload and retry';
  end if;
  if v_review_status <> 'approved' then
    raise exception 'only an approved inspection can be reopened';
  end if;

  select array_agg(item.item_index order by item.item_index)
  into v_indexes
  from public.checklist_inspection_items item
  where item.inspection_id = p_inspection_id;

  perform set_config('app.allow_approved_reopen', 'true', true);
  perform set_config('app.audit_reason', trim(p_reason), true);

  update public.checklist_inspections
  set status = 'draft',
      review_status = 'returned',
      return_item_indexes = coalesce(v_indexes, '{}'::integer[]),
      workflow_note = trim(p_reason),
      workflow_changed_at = now(),
      workflow_changed_by = auth.uid(),
      approved_at = null,
      approved_by = null,
      reopened_at = now(),
      reopened_by = auth.uid(),
      reopen_reason = trim(p_reason),
      reopen_count = reopen_count + 1,
      version = version + 1
  where id = p_inspection_id
  returning version into v_version;

  perform public.append_checklist_audit(
    'inspection.reopened',
    'inspection',
    p_inspection_id::text,
    v_site_id,
    v_org_id,
    v_old,
    jsonb_build_object(
      'status', 'draft',
      'review_status', 'returned',
      'reopened_by', auth.uid(),
      'reopen_count', (
        select reopen_count from public.checklist_inspections
        where id = p_inspection_id
      )
    ),
    trim(p_reason),
    jsonb_build_object('return_item_indexes', coalesce(v_indexes, '{}'::integer[]))
  );

  return v_version;
end;
$$;

revoke all on function public.reopen_approved_checklist_inspection(
  uuid, bigint, text
) from public, anon;
grant execute on function public.reopen_approved_checklist_inspection(
  uuid, bigint, text
) to authenticated;

comment on column public.checklist_inspections.return_item_indexes is
  'Checklist item indexes explicitly selected by the reviewer when returning a submitted inspection.';
comment on column public.profiles.can_reopen_approved_inspections is
  'Exceptional permission. Platform owner may grant it; approved inspections remain immutable otherwise.';
