-- v1.5.0: first company setup must finish with a checklist assignment.

create or replace function public.create_organization_custom_template(
  p_name_en text,
  p_name_ar text default ''
)
returns uuid
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_org uuid := public.current_home_organization_id();
  v_id uuid;
  v_name_en text := trim(coalesce(p_name_en, ''));
  v_name_ar text := trim(coalesce(p_name_ar, ''));
  v_code text;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;
  if v_org is null or not public.is_org_super_admin(v_org) then
    raise exception 'Organization administrator access required';
  end if;
  if length(v_name_en) < 2 then
    raise exception 'Checklist name is required';
  end if;

  v_code := 'CUSTOM_' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));

  insert into public.checklist_templates (
    code, name_en, name_ar, is_active,
    family_code, version_number, lifecycle_status, organization_id
  )
  values (
    v_code,
    v_name_en,
    case when v_name_ar = '' then v_name_en else v_name_ar end,
    true,
    v_code,
    1,
    'draft',
    v_org
  )
  returning id into v_id;

  return v_id;
end;
$$;

revoke all on function public.create_organization_custom_template(text,text)
  from public, anon;
grant execute on function public.create_organization_custom_template(text,text)
  to authenticated;


create or replace function public.complete_initial_company_setup_v15(
  p_site_name_en text,
  p_site_name_ar text,
  p_building_code text,
  p_building_name_en text,
  p_building_name_ar text,
  p_floor_code text,
  p_floor_name_en text,
  p_floor_name_ar text,
  p_floor_level integer,
  p_area_code text,
  p_area_name_en text,
  p_area_name_ar text,
  p_area_type text,
  p_template_id uuid,
  p_checklist_name_en text default '',
  p_checklist_name_ar text default '',
  p_service_type_code text default 'other'
)
returns jsonb
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_org uuid := public.current_home_organization_id();
  v_site uuid;
  v_building uuid;
  v_floor uuid;
  v_area uuid;
  v_assignment uuid;
  v_site_en text := trim(coalesce(p_site_name_en, ''));
  v_site_ar text := trim(coalesce(p_site_name_ar, ''));
  v_building_code text := trim(coalesce(p_building_code, ''));
  v_building_en text := trim(coalesce(p_building_name_en, ''));
  v_building_ar text := trim(coalesce(p_building_name_ar, ''));
  v_floor_code text := trim(coalesce(p_floor_code, ''));
  v_floor_en text := trim(coalesce(p_floor_name_en, ''));
  v_floor_ar text := trim(coalesce(p_floor_name_ar, ''));
  v_area_code text := trim(coalesce(p_area_code, ''));
  v_area_en text := trim(coalesce(p_area_name_en, ''));
  v_area_ar text := trim(coalesce(p_area_name_ar, ''));
  v_area_type text := lower(trim(coalesce(p_area_type, 'other')));
  v_template public.checklist_templates%rowtype;
  v_checklist_en text := trim(coalesce(p_checklist_name_en, ''));
  v_checklist_ar text := trim(coalesce(p_checklist_name_ar, ''));
  v_service text := lower(trim(coalesce(p_service_type_code, 'other')));
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;
  if v_org is null or not public.is_org_super_admin(v_org) then
    raise exception 'Organization administrator access required';
  end if;
  if not exists (
    select 1
    from public.organizations
    where id = v_org
      and self_service = true
      and setup_completed = false
  ) then
    raise exception 'Initial company setup is not available';
  end if;
  if not public.organization_subscription_allows_access(v_org) then
    raise exception 'An active subscription is required before company setup';
  end if;

  if length(v_site_en) < 2
     or length(v_building_code) < 1
     or length(v_building_en) < 2
     or length(v_floor_code) < 1
     or length(v_floor_en) < 2
     or length(v_area_code) < 1
     or length(v_area_en) < 2 then
    raise exception 'Site, building, floor and area details are required';
  end if;

  select * into v_template
  from public.checklist_templates
  where id = p_template_id
    and is_active;

  if not found then
    raise exception 'Checklist template not found';
  end if;
  if v_template.organization_id is not null
     and v_template.organization_id <> v_org then
    raise exception 'Checklist template belongs to another organization';
  end if;

  if v_checklist_en = '' then
    v_checklist_en := v_template.name_en;
  end if;
  if v_checklist_ar = '' then
    v_checklist_ar := coalesce(nullif(v_template.name_ar, ''), v_checklist_en);
  end if;

  if not exists (
    select 1
    from public.checklist_service_types
    where code = v_service
      and is_active
  ) then
    v_service := 'other';
  end if;

  insert into public.sites (
    organization_id, name_en, name_ar, location, building_code,
    checklist_type, is_active
  )
  values (
    v_org,
    v_site_en,
    case when v_site_ar = '' then v_site_en else v_site_ar end,
    v_site_en,
    null,
    'DEFAULT',
    true
  )
  returning id into v_site;

  insert into public.facility_buildings (
    site_id, code, name_en, name_ar, is_active, sort_order
  )
  values (
    v_site, v_building_code, v_building_en,
    case when v_building_ar = '' then null else v_building_ar end,
    true, 10
  )
  returning id into v_building;

  insert into public.facility_floors (
    building_id, code, name_en, name_ar, level_number, is_active, sort_order
  )
  values (
    v_building, v_floor_code, v_floor_en,
    case when v_floor_ar = '' then null else v_floor_ar end,
    p_floor_level, true, 10
  )
  returning id into v_floor;

  insert into public.facility_areas (
    floor_id, code, name_en, name_ar, area_type, is_active, sort_order
  )
  values (
    v_floor, v_area_code, v_area_en,
    case when v_area_ar = '' then null else v_area_ar end,
    case when v_area_type = '' then 'other' else v_area_type end,
    true, 10
  )
  returning id into v_area;

  insert into public.checklist_assignments (
    organization_id, site_id, building_id, floor_id, area_id,
    template_id, template_code_snapshot,
    name_en, name_ar, service_type_code, is_active, sort_order
  )
  values (
    v_org, v_site, v_building, v_floor, v_area,
    v_template.id, v_template.code,
    v_checklist_en,
    nullif(v_checklist_ar, ''),
    v_service,
    true,
    10
  )
  returning id into v_assignment;

  update public.organizations
  set setup_completed = true,
      updated_at = now()
  where id = v_org;

  return jsonb_build_object(
    'site_id', v_site,
    'building_id', v_building,
    'floor_id', v_floor,
    'area_id', v_area,
    'checklist_assignment_id', v_assignment,
    'template_id', v_template.id
  );
end;
$$;

revoke all on function public.complete_initial_company_setup_v15(
  text,text,text,text,text,text,text,text,integer,text,text,text,text,
  uuid,text,text,text
) from public, anon;
grant execute on function public.complete_initial_company_setup_v15(
  text,text,text,text,text,text,text,text,integer,text,text,text,text,
  uuid,text,text,text
) to authenticated;

comment on function public.complete_initial_company_setup_v15(
  text,text,text,text,text,text,text,text,integer,text,text,text,text,
  uuid,text,text,text
) is
  'Atomic first-run setup: Site -> Building -> Floor -> Area -> Checklist assignment.';
