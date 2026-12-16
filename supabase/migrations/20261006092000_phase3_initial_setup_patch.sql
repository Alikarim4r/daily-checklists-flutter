-- Phase 3 corrective migration.
-- The initial setup wizard was added after 20261006090000 had already been
-- applied remotely, so it must be delivered under a new migration version.

alter table public.organizations
  add column if not exists setup_completed boolean not null default false;

create or replace function public.complete_initial_company_setup(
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
  p_area_type text default 'other'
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
begin
  if auth.uid() is null then raise exception 'Not authenticated'; end if;
  if v_org is null or not public.is_org_super_admin(v_org) then
    raise exception 'Organization administrator access required';
  end if;
  if not exists (
    select 1 from public.organizations
    where id = v_org and self_service = true
  ) then
    raise exception 'Initial setup is only available for self-service companies';
  end if;
  if exists (
    select 1 from public.organizations
    where id = v_org and setup_completed = true
  ) then
    raise exception 'Company setup is already completed';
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

  update public.organizations
  set setup_completed = true, updated_at = now()
  where id = v_org;

  return jsonb_build_object(
    'site_id', v_site,
    'building_id', v_building,
    'floor_id', v_floor,
    'area_id', v_area
  );
end;
$$;

revoke all on function public.complete_initial_company_setup(
  text,text,text,text,text,text,text,text,integer,text,text,text,text
) from public, anon;
grant execute on function public.complete_initial_company_setup(
  text,text,text,text,text,text,text,text,integer,text,text,text,text
) to authenticated;
