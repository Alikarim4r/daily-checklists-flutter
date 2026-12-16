-- Phase 3: self-service company onboarding + company administration.
-- Existing organizations remain unchanged. Only CheckAdmin registrations that
-- explicitly carry requested_role=company_owner_request can bootstrap a company.

alter table public.profiles
  add column if not exists self_service_company_signup boolean not null default false;

alter table public.organizations
  add column if not exists self_service boolean not null default false,
  add column if not exists country_code text not null default 'QA',
  add column if not exists default_language text not null default 'en',
  add column if not exists setup_completed boolean not null default false;

alter table public.organizations
  drop constraint if exists organizations_country_code_format;
alter table public.organizations
  add constraint organizations_country_code_format
  check (country_code ~ '^[A-Z]{2}$');

alter table public.organizations
  drop constraint if exists organizations_default_language_allowed;
alter table public.organizations
  add constraint organizations_default_language_allowed
  check (default_language in ('en','ar','bn','hi','ml','tl','ta'));

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_company_signup boolean :=
    coalesce(new.raw_user_meta_data->>'requested_role', '') = 'company_owner_request';
begin
  insert into public.profiles (
    id, full_name, email, role, is_active, approval_status,
    self_service_company_signup
  )
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
    new.email,
    'viewer',
    false,
    'pending',
    v_company_signup
  )
  on conflict (id) do update set
    full_name = excluded.full_name,
    email = excluded.email,
    self_service_company_signup =
      public.profiles.self_service_company_signup or excluded.self_service_company_signup,
    updated_at = now();
  return new;
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;

create or replace function public.create_self_service_company(
  p_name_en text,
  p_name_ar text default null,
  p_country_code text default 'QA',
  p_default_language text default 'en'
)
returns uuid
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_user uuid := auth.uid();
  v_profile public.profiles%rowtype;
  v_org uuid;
  v_name_en text := trim(coalesce(p_name_en, ''));
  v_name_ar text := trim(coalesce(p_name_ar, ''));
  v_country text := upper(trim(coalesce(p_country_code, 'QA')));
  v_language text := lower(trim(coalesce(p_default_language, 'en')));
begin
  if v_user is null then
    raise exception 'Not authenticated';
  end if;

  select * into v_profile
  from public.profiles
  where id = v_user
  for update;

  if not found then
    raise exception 'Profile not found';
  end if;

  if not v_profile.self_service_company_signup then
    raise exception 'This account is not eligible for self-service company creation';
  end if;

  if v_profile.home_organization_id is not null then
    return v_profile.home_organization_id;
  end if;

  if v_profile.approval_status <> 'pending' or v_profile.is_active then
    raise exception 'Account is not in onboarding state';
  end if;

  if length(v_name_en) < 2 then
    raise exception 'Company name is required';
  end if;

  if v_country !~ '^[A-Z]{2}$' then
    raise exception 'Country code must be ISO alpha-2';
  end if;

  if v_language not in ('en','ar','bn','hi','ml','tl','ta') then
    raise exception 'Unsupported default language';
  end if;

  insert into public.organizations (
    name_en, name_ar, is_active, self_service, country_code, default_language
  )
  values (
    v_name_en,
    case when v_name_ar = '' then v_name_en else v_name_ar end,
    true,
    true,
    v_country,
    v_language
  )
  returning id into v_org;

  insert into public.checklist_org_policies (organization_id)
  values (v_org)
  on conflict (organization_id) do nothing;

  insert into public.organization_subscriptions (
    organization_id, provider, plan_tier, subscription_state, auto_renewing
  )
  values (v_org, 'google_play', 'starter', 'inactive', false)
  on conflict (organization_id) do nothing;

  update public.profiles
  set role = 'super_admin',
      approval_status = 'approved',
      is_active = true,
      home_organization_id = v_org,
      approval_note = 'self_service_company_onboarding',
      approved_at = now(),
      approved_by = null,
      updated_at = now()
  where id = v_user;

  insert into public.user_location_access (
    user_id, role, organization_id, can_read, can_write, can_manage
  )
  values (v_user, 'super_admin', v_org, true, true, true)
  on conflict (user_id, organization_id)
    where organization_id is not null and legacy_user_site_access_id is null
  do update set
    role = 'super_admin',
    can_read = true,
    can_write = true,
    can_manage = true,
    valid_from = null,
    valid_until = null,
    updated_at = now();

  return v_org;
end;
$$;

revoke all on function public.create_self_service_company(text,text,text,text)
  from public, anon;
grant execute on function public.create_self_service_company(text,text,text,text)
  to authenticated;

create or replace function public.update_my_organization_profile(
  p_name_en text,
  p_name_ar text,
  p_country_code text,
  p_default_language text
)
returns void
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_org uuid := public.current_home_organization_id();
  v_name_en text := trim(coalesce(p_name_en, ''));
  v_name_ar text := trim(coalesce(p_name_ar, ''));
  v_country text := upper(trim(coalesce(p_country_code, 'QA')));
  v_language text := lower(trim(coalesce(p_default_language, 'en')));
begin
  if auth.uid() is null then raise exception 'Not authenticated'; end if;
  if v_org is null or not public.is_org_super_admin(v_org) then
    raise exception 'Organization administrator access required';
  end if;
  if length(v_name_en) < 2 then raise exception 'Company name is required'; end if;
  if v_country !~ '^[A-Z]{2}$' then raise exception 'Invalid country code'; end if;
  if v_language not in ('en','ar','bn','hi','ml','tl','ta') then
    raise exception 'Unsupported default language';
  end if;

  update public.organizations
  set name_en = v_name_en,
      name_ar = case when v_name_ar = '' then v_name_en else v_name_ar end,
      country_code = v_country,
      default_language = v_language,
      updated_at = now()
  where id = v_org;
end;
$$;

revoke all on function public.update_my_organization_profile(text,text,text,text)
  from public, anon;
grant execute on function public.update_my_organization_profile(text,text,text,text)
  to authenticated;

create or replace function public.company_usage_summary()
returns table (
  organization_id uuid,
  users_count bigint,
  sites_count bigint,
  buildings_count bigint,
  floors_count bigint,
  areas_count bigint,
  checklists_count bigint
)
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  with mine as (
    select case
      when public.is_platform_owner() then null::uuid
      else public.current_home_organization_id()
    end as organization_id
  )
  select
    o.id,
    (select count(*) from public.profiles p where p.home_organization_id = o.id),
    (select count(*) from public.sites s
      where s.organization_id = o.id and s.building_code is null),
    (select count(*) from public.facility_buildings b
      join public.sites s on s.id = b.site_id
      where s.organization_id = o.id),
    (select count(*) from public.facility_floors f
      join public.facility_buildings b on b.id = f.building_id
      join public.sites s on s.id = b.site_id
      where s.organization_id = o.id),
    (select count(*) from public.facility_areas a
      join public.facility_floors f on f.id = a.floor_id
      join public.facility_buildings b on b.id = f.building_id
      join public.sites s on s.id = b.site_id
      where s.organization_id = o.id),
    (select count(*) from public.checklist_assignments ca
      where ca.organization_id = o.id)
  from public.organizations o, mine
  where (mine.organization_id is not null and o.id = mine.organization_id)
     or (public.is_platform_owner() and false);
$$;

revoke all on function public.company_usage_summary() from public, anon;
grant execute on function public.company_usage_summary() to authenticated;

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

-- Company super-admins may change safe organization profile fields only through
-- update_my_organization_profile(); direct organization writes remain owner-only.
