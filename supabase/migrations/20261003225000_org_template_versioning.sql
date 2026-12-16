-- Organization-scoped checklist versioning for Library-installed templates.
-- Global templates remain platform-owner managed.

create or replace function public.can_manage_checklist_template_version(
  p_template_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select exists (
    select 1
    from public.checklist_templates t
    where t.id = p_template_id
      and (
        public.is_platform_owner()
        or (
          t.organization_id is not null
          and public.is_org_super_admin(t.organization_id)
        )
      )
  );
$$;
revoke all on function public.can_manage_checklist_template_version(uuid)
  from public, anon;
grant execute on function public.can_manage_checklist_template_version(uuid)
  to authenticated;
create or replace function public.clone_checklist_template_version(
  p_source_template_id uuid,
  p_reason text default ''
)
returns uuid
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_source public.checklist_templates%rowtype;
  v_new_id uuid;
  v_version int;
  v_code text;
begin
  select * into v_source
  from public.checklist_templates
  where id = p_source_template_id
  for share;

  if v_source.id is null then
    raise exception 'checklist template not found';
  end if;
  if not public.can_manage_checklist_template_version(v_source.id) then
    raise exception 'not authorized to create a checklist version';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(
      v_source.family_code || ':' || coalesce(v_source.organization_id::text, 'global'),
      0
    )
  );

  select coalesce(max(version_number), 0) + 1 into v_version
  from public.checklist_templates
  where family_code = v_source.family_code
    and organization_id is not distinct from v_source.organization_id;

  v_code := left(v_source.family_code, 48) || '_V' || v_version;
  perform set_config('app.audit_reason', nullif(trim(p_reason), ''), true);

  insert into public.checklist_templates (
    code, family_code, version_number, lifecycle_status, source_template_id,
    name_en, name_ar, is_active, form_theme, form_theme_accent,
    organization_id, library_template_id, library_source_version
  ) values (
    v_code, v_source.family_code, v_version, 'draft', v_source.id,
    v_source.name_en, v_source.name_ar, false,
    v_source.form_theme, v_source.form_theme_accent,
    v_source.organization_id, v_source.library_template_id,
    v_source.library_source_version
  ) returning id into v_new_id;

  insert into public.checklist_template_items (
    template_id, item_index, default_answer,
    description_en, description_ar, description_bn, description_hi,
    description_ml, description_tl, description_ta,
    sort_order, is_active, overdue_after_days
  )
  select
    v_new_id, item_index, default_answer,
    description_en, description_ar, description_bn, description_hi,
    description_ml, description_tl, description_ta,
    sort_order, is_active, overdue_after_days
  from public.checklist_template_items
  where template_id = v_source.id;

  return v_new_id;
end;
$$;
revoke all on function public.clone_checklist_template_version(uuid, text)
  from public, anon;
grant execute on function public.clone_checklist_template_version(uuid, text)
  to authenticated;
create or replace function public.publish_checklist_template_version(
  p_template_id uuid,
  p_reason text
)
returns void
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_template public.checklist_templates%rowtype;
begin
  if nullif(trim(p_reason), '') is null then
    raise exception 'a publication reason is required';
  end if;

  select * into v_template
  from public.checklist_templates
  where id = p_template_id
  for update;

  if v_template.id is null then
    raise exception 'checklist template not found';
  end if;
  if not public.can_manage_checklist_template_version(v_template.id) then
    raise exception 'not authorized to publish this checklist version';
  end if;
  if v_template.lifecycle_status <> 'draft' then
    raise exception 'only a draft checklist version can be published';
  end if;
  if not exists (
    select 1
    from public.checklist_template_items item
    where item.template_id = p_template_id
      and item.is_active
  ) then
    raise exception 'cannot publish an empty checklist version';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(
      v_template.family_code || ':' || coalesce(v_template.organization_id::text, 'global'),
      0
    )
  );
  perform set_config('app.audit_reason', trim(p_reason), true);

  update public.checklist_templates
  set lifecycle_status = 'retired',
      is_active = false
  where family_code = v_template.family_code
    and organization_id is not distinct from v_template.organization_id
    and lifecycle_status = 'published';

  update public.checklist_templates
  set lifecycle_status = 'published',
      is_active = true,
      published_at = now(),
      published_by = auth.uid()
  where id = p_template_id;

  update public.sites site
  set checklist_type = v_template.code
  where (
      v_template.organization_id is null
      or site.organization_id = v_template.organization_id
    )
    and site.checklist_type in (
      select version.code
      from public.checklist_templates version
      where version.family_code = v_template.family_code
        and version.organization_id is not distinct from v_template.organization_id
        and version.id <> p_template_id
    );

  if v_template.organization_id is not null
     and v_template.library_template_id is not null
     and v_template.library_source_version is not null then
    update public.organization_library_installs
    set installed_template_id = p_template_id
    where organization_id = v_template.organization_id
      and library_template_id = v_template.library_template_id
      and library_version = v_template.library_source_version;
  end if;
end;
$$;
revoke all on function public.publish_checklist_template_version(uuid, text)
  from public, anon;
grant execute on function public.publish_checklist_template_version(uuid, text)
  to authenticated;
