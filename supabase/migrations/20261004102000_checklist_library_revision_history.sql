-- Immutable snapshots for library catalog revisions. The live library row keeps
-- the current revision; this table preserves every historical revision and its
-- seven-language item payload for audit/recovery/version comparisons.

create table if not exists public.checklist_library_revisions (
  library_template_id uuid not null
    references public.checklist_library_templates(id) on delete cascade,
  version_number int not null check (version_number > 0),
  template_snapshot jsonb not null,
  items_snapshot jsonb not null,
  captured_at timestamptz not null default now(),
  primary key (library_template_id, version_number)
);
alter table public.checklist_library_revisions enable row level security;
revoke all on public.checklist_library_revisions from anon, authenticated;
grant select on public.checklist_library_revisions to authenticated;
drop policy if exists checklist_library_revisions_read
  on public.checklist_library_revisions;
create policy checklist_library_revisions_read
  on public.checklist_library_revisions for select to authenticated
  using (public.is_platform_owner() or public.is_approved_active_user());
create or replace function public.snapshot_checklist_library_revision(
  p_template_id uuid,
  p_version_number int
)
returns void
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_template public.checklist_library_templates%rowtype;
  v_items jsonb;
begin
  select * into v_template
  from public.checklist_library_templates
  where id = p_template_id;
  if v_template.id is null then return; end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'item_index', i.item_index,
        'default_answer', i.default_answer,
        'description_en', i.description_en,
        'description_ar', i.description_ar,
        'description_bn', i.description_bn,
        'description_hi', i.description_hi,
        'description_ml', i.description_ml,
        'description_tl', i.description_tl,
        'description_ta', i.description_ta,
        'sort_order', i.sort_order,
        'overdue_after_days', i.overdue_after_days,
        'is_active', i.is_active
      ) order by i.sort_order, i.item_index
    ), '[]'::jsonb
  ) into v_items
  from public.checklist_library_template_items i
  where i.library_template_id = p_template_id;

  insert into public.checklist_library_revisions (
    library_template_id, version_number, template_snapshot, items_snapshot
  ) values (
    p_template_id,
    p_version_number,
    jsonb_build_object(
      'slug', v_template.slug,
      'category_id', v_template.category_id,
      'version_number', p_version_number,
      'name_en', v_template.name_en,
      'name_ar', v_template.name_ar,
      'description_en', v_template.description_en,
      'description_ar', v_template.description_ar,
      'facility_tags', to_jsonb(v_template.facility_tags),
      'languages', to_jsonb(v_template.languages),
      'access_model', v_template.access_model,
      'minimum_plan_tier', v_template.minimum_plan_tier,
      'google_play_product_id', v_template.google_play_product_id,
      'list_price_minor', v_template.list_price_minor,
      'list_price_currency', v_template.list_price_currency,
      'form_theme', v_template.form_theme,
      'form_theme_accent', v_template.form_theme_accent,
      'published_at', v_template.published_at
    ),
    v_items
  ) on conflict (library_template_id, version_number) do nothing;
end;
$$;
create or replace function public.capture_library_revision_before_version_change()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
begin
  if new.version_number is distinct from old.version_number then
    perform public.snapshot_checklist_library_revision(old.id, old.version_number);
  end if;
  return new;
end;
$$;
drop trigger if exists checklist_library_snapshot_before_version_change
  on public.checklist_library_templates;
create trigger checklist_library_snapshot_before_version_change
  before update of version_number on public.checklist_library_templates
  for each row execute function public.capture_library_revision_before_version_change();
create or replace function public.capture_library_revision_after_publish()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
begin
  if new.is_published and (not old.is_published or new.version_number is distinct from old.version_number) then
    perform public.snapshot_checklist_library_revision(new.id, new.version_number);
  end if;
  return new;
end;
$$;
drop trigger if exists checklist_library_snapshot_after_publish
  on public.checklist_library_templates;
create trigger checklist_library_snapshot_after_publish
  after update of is_published, version_number on public.checklist_library_templates
  for each row execute function public.capture_library_revision_after_publish();
revoke all on function public.snapshot_checklist_library_revision(uuid,int) from public, anon, authenticated;
revoke all on function public.capture_library_revision_before_version_change() from public;
revoke all on function public.capture_library_revision_after_publish() from public;
