-- Daily Checklists — Phase 1: canonical location hierarchy + permission scope
-- Final hierarchy: Organization -> Zone (optional) -> Site -> Building -> Floor
-- -> Area -> Checklist assignment.
--
-- This migration is intentionally additive. The legacy sites/checklist_type
-- model remains available while CheckIn/CheckView are moved to the new
-- hierarchy in Phase 2.

-- ---------------------------------------------------------------------------
-- Canonical hierarchy
-- ---------------------------------------------------------------------------

create table if not exists public.facility_buildings (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null references public.sites (id) on delete cascade,
  legacy_site_id uuid references public.sites (id) on delete set null,
  code text not null,
  name_en text not null,
  name_ar text,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint facility_buildings_site_code_unique unique (site_id, code),
  constraint facility_buildings_legacy_site_unique unique (legacy_site_id),
  constraint facility_buildings_code_not_empty check (char_length(trim(code)) > 0),
  constraint facility_buildings_name_en_not_empty check (char_length(trim(name_en)) > 0)
);

create table if not exists public.facility_floors (
  id uuid primary key default gen_random_uuid(),
  building_id uuid not null references public.facility_buildings (id) on delete cascade,
  code text not null,
  name_en text not null,
  name_ar text,
  level_number integer,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint facility_floors_building_code_unique unique (building_id, code),
  constraint facility_floors_code_not_empty check (char_length(trim(code)) > 0),
  constraint facility_floors_name_en_not_empty check (char_length(trim(name_en)) > 0)
);

create table if not exists public.facility_areas (
  id uuid primary key default gen_random_uuid(),
  floor_id uuid not null references public.facility_floors (id) on delete cascade,
  code text not null,
  name_en text not null,
  name_ar text,
  area_type text not null default 'other',
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint facility_areas_floor_code_unique unique (floor_id, code),
  constraint facility_areas_code_not_empty check (char_length(trim(code)) > 0),
  constraint facility_areas_name_en_not_empty check (char_length(trim(name_en)) > 0),
  constraint facility_areas_type_not_empty check (char_length(trim(area_type)) > 0)
);

create table if not exists public.checklist_service_types (
  code text primary key,
  name_en text not null,
  name_ar text not null,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint checklist_service_types_code_format
    check (code ~ '^[a-z][a-z0-9_]*$')
);

insert into public.checklist_service_types
  (code, name_en, name_ar, sort_order)
values
  ('maintenance', 'Maintenance', 'الصيانة', 10),
  ('cleaning', 'Cleaning', 'النظافة', 20),
  ('soft_services', 'Soft Services', 'الخدمات الناعمة', 30),
  ('hard_services', 'Hard Services', 'الخدمات الفنية', 40),
  ('safety', 'Safety', 'السلامة', 50),
  ('hygiene', 'Hygiene', 'الصحة والنظافة', 60),
  ('other', 'Other', 'أخرى', 999)
on conflict (code) do update set
  name_en = excluded.name_en,
  name_ar = excluded.name_ar,
  sort_order = excluded.sort_order;

create table if not exists public.checklist_assignments (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  site_id uuid not null references public.sites (id) on delete cascade,
  building_id uuid not null references public.facility_buildings (id) on delete cascade,
  floor_id uuid not null references public.facility_floors (id) on delete cascade,
  area_id uuid not null references public.facility_areas (id) on delete cascade,
  template_id uuid references public.checklist_templates (id) on delete restrict,
  template_code_snapshot text not null default '',
  name_en text not null,
  name_ar text,
  service_type_code text not null default 'other'
    references public.checklist_service_types (code) on delete restrict,
  legacy_site_id uuid references public.sites (id) on delete set null,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint checklist_assignments_legacy_site_unique unique (legacy_site_id),
  constraint checklist_assignments_name_en_not_empty
    check (char_length(trim(name_en)) > 0)
);

create index if not exists facility_buildings_site_idx
  on public.facility_buildings (site_id, sort_order, code);
create index if not exists facility_floors_building_idx
  on public.facility_floors (building_id, sort_order, level_number);
create index if not exists facility_areas_floor_idx
  on public.facility_areas (floor_id, sort_order, name_en);
create index if not exists checklist_assignments_area_idx
  on public.checklist_assignments (area_id, is_active, sort_order);
create index if not exists checklist_assignments_scope_idx
  on public.checklist_assignments
    (organization_id, site_id, building_id, floor_id, area_id);
create index if not exists checklist_assignments_template_idx
  on public.checklist_assignments (template_id)
  where template_id is not null;
create index if not exists checklist_assignments_service_type_idx
  on public.checklist_assignments (service_type_code, is_active);

drop trigger if exists facility_buildings_set_updated_at
  on public.facility_buildings;
create trigger facility_buildings_set_updated_at
  before update on public.facility_buildings
  for each row execute function public.set_updated_at();

drop trigger if exists facility_floors_set_updated_at
  on public.facility_floors;
create trigger facility_floors_set_updated_at
  before update on public.facility_floors
  for each row execute function public.set_updated_at();

drop trigger if exists facility_areas_set_updated_at
  on public.facility_areas;
create trigger facility_areas_set_updated_at
  before update on public.facility_areas
  for each row execute function public.set_updated_at();

drop trigger if exists checklist_service_types_set_updated_at
  on public.checklist_service_types;
create trigger checklist_service_types_set_updated_at
  before update on public.checklist_service_types
  for each row execute function public.set_updated_at();

drop trigger if exists checklist_assignments_set_updated_at
  on public.checklist_assignments;
create trigger checklist_assignments_set_updated_at
  before update on public.checklist_assignments
  for each row execute function public.set_updated_at();

-- Checklist assignment rows deliberately carry ancestor ids. Enforce that the
-- denormalized ids always describe one real path through the hierarchy.
create or replace function public.validate_checklist_assignment_hierarchy()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_site_id uuid;
  v_building_id uuid;
  v_organization_id uuid;
  v_template_org uuid;
begin
  select floor.building_id, building.site_id, site.organization_id
    into v_building_id, v_site_id, v_organization_id
  from public.facility_areas area
  join public.facility_floors floor on floor.id = area.floor_id
  join public.facility_buildings building on building.id = floor.building_id
  join public.sites site on site.id = building.site_id
  where area.id = new.area_id
    and floor.id = new.floor_id;

  if v_site_id is null
     or v_building_id is distinct from new.building_id
     or v_site_id is distinct from new.site_id
     or v_organization_id is distinct from new.organization_id then
    raise exception 'checklist assignment hierarchy is inconsistent';
  end if;

  if new.template_id is not null then
    select organization_id into v_template_org
    from public.checklist_templates
    where id = new.template_id;

    if not found then
      raise exception 'checklist template not found';
    end if;
    if v_template_org is not null
       and v_template_org is distinct from new.organization_id then
      raise exception 'organization template cannot be assigned outside its organization';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists checklist_assignments_validate_hierarchy
  on public.checklist_assignments;
create trigger checklist_assignments_validate_hierarchy
  before insert or update of
    organization_id, site_id, building_id, floor_id, area_id, template_id
  on public.checklist_assignments
  for each row execute function public.validate_checklist_assignment_hierarchy();

-- ---------------------------------------------------------------------------
-- Permission scopes
-- ---------------------------------------------------------------------------

create table if not exists public.user_location_access (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  role public.user_role not null default 'viewer',
  organization_id uuid references public.organizations (id) on delete cascade,
  zone_id uuid references public.zones (id) on delete cascade,
  site_id uuid references public.sites (id) on delete cascade,
  building_id uuid references public.facility_buildings (id) on delete cascade,
  floor_id uuid references public.facility_floors (id) on delete cascade,
  area_id uuid references public.facility_areas (id) on delete cascade,
  can_read boolean not null default true,
  can_write boolean not null default false,
  can_manage boolean not null default false,
  valid_from timestamptz,
  valid_until timestamptz,
  legacy_user_site_access_id uuid unique
    references public.user_site_access (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint user_location_access_exactly_one_scope check (
    num_nonnulls(
      organization_id, zone_id, site_id, building_id, floor_id, area_id
    ) = 1
  ),
  constraint user_location_access_valid_window check (
    valid_from is null or valid_until is null or valid_until > valid_from
  )
);

create unique index if not exists user_location_access_org_uidx
  on public.user_location_access (user_id, organization_id)
  where organization_id is not null and legacy_user_site_access_id is null;
create unique index if not exists user_location_access_zone_uidx
  on public.user_location_access (user_id, zone_id)
  where zone_id is not null and legacy_user_site_access_id is null;
create unique index if not exists user_location_access_site_uidx
  on public.user_location_access (user_id, site_id)
  where site_id is not null and legacy_user_site_access_id is null;
create unique index if not exists user_location_access_building_uidx
  on public.user_location_access (user_id, building_id)
  where building_id is not null and legacy_user_site_access_id is null;
create unique index if not exists user_location_access_floor_uidx
  on public.user_location_access (user_id, floor_id)
  where floor_id is not null and legacy_user_site_access_id is null;
create unique index if not exists user_location_access_area_uidx
  on public.user_location_access (user_id, area_id)
  where area_id is not null and legacy_user_site_access_id is null;
create index if not exists user_location_access_user_idx
  on public.user_location_access (user_id, valid_from, valid_until);

drop trigger if exists user_location_access_set_updated_at
  on public.user_location_access;
create trigger user_location_access_set_updated_at
  before update on public.user_location_access
  for each row execute function public.set_updated_at();

create table if not exists public.user_checklist_service_access (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  organization_id uuid not null
    references public.organizations (id) on delete cascade,
  service_type_code text not null
    references public.checklist_service_types (code) on delete cascade,
  can_read boolean not null default true,
  can_write boolean not null default false,
  can_manage boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint user_checklist_service_access_unique
    unique (user_id, organization_id, service_type_code)
);

drop trigger if exists user_checklist_service_access_set_updated_at
  on public.user_checklist_service_access;
create trigger user_checklist_service_access_set_updated_at
  before update on public.user_checklist_service_access
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Add canonical location identity to inspections without altering legacy fields.
-- ---------------------------------------------------------------------------

alter table public.checklist_inspections
  add column if not exists checklist_assignment_id uuid
    references public.checklist_assignments (id) on delete restrict,
  add column if not exists building_id uuid
    references public.facility_buildings (id) on delete restrict,
  add column if not exists floor_id uuid
    references public.facility_floors (id) on delete restrict,
  add column if not exists area_id uuid
    references public.facility_areas (id) on delete restrict;

create index if not exists checklist_inspections_assignment_idx
  on public.checklist_inspections (checklist_assignment_id)
  where checklist_assignment_id is not null;
create index if not exists checklist_inspections_area_date_idx
  on public.checklist_inspections (area_id, inspection_date desc)
  where area_id is not null;

-- ---------------------------------------------------------------------------
-- Legacy backfill
-- ---------------------------------------------------------------------------

-- Every old checklist unit becomes a canonical Building -> ALL floor -> Area
-- path. This mapping is lossless and intentionally conservative: Phase 3 can
-- rename/reorganize the imported legacy nodes without touching inspections.
insert into public.facility_buildings (
  site_id, legacy_site_id, code, name_en, name_ar, is_active, sort_order
)
select
  coalesce(legacy.parent_site_id, legacy.id),
  legacy.id,
  coalesce(nullif(trim(legacy.building_code), ''), 'LEGACY_' || left(legacy.id::text, 8)),
  legacy.name_en,
  nullif(legacy.name_ar, ''),
  legacy.is_active,
  row_number() over (
    partition by coalesce(legacy.parent_site_id, legacy.id)
    order by legacy.building_code, legacy.name_en
  )::int
from public.sites legacy
where legacy.building_code is not null
on conflict (legacy_site_id) do update set
  code = excluded.code,
  name_en = excluded.name_en,
  name_ar = excluded.name_ar,
  is_active = excluded.is_active;

insert into public.facility_floors (
  building_id, code, name_en, name_ar, level_number, is_active, sort_order
)
select
  building.id,
  'ALL',
  'All Floors',
  'كل الأدوار',
  null,
  building.is_active,
  0
from public.facility_buildings building
where building.legacy_site_id is not null
on conflict (building_id, code) do nothing;

insert into public.facility_areas (
  floor_id, code, name_en, name_ar, area_type, is_active, sort_order
)
select
  floor.id,
  'LEGACY',
  legacy.name_en,
  nullif(legacy.name_ar, ''),
  case
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(washroom|toilet|wudu|ablution)' then 'washroom'
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(pantry)' then 'pantry'
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(kitchen)' then 'kitchen'
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(prayer|mosque)' then 'prayer_hall'
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(plant|mechanical|mep)' then 'plant_room'
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(office)' then 'office'
    else 'other'
  end,
  legacy.is_active,
  0
from public.facility_buildings building
join public.sites legacy on legacy.id = building.legacy_site_id
join public.facility_floors floor
  on floor.building_id = building.id and floor.code = 'ALL'
on conflict (floor_id, code) do update set
  name_en = excluded.name_en,
  name_ar = excluded.name_ar,
  area_type = excluded.area_type,
  is_active = excluded.is_active;

insert into public.checklist_assignments (
  organization_id, site_id, building_id, floor_id, area_id,
  template_id, template_code_snapshot, name_en, name_ar,
  service_type_code, legacy_site_id, is_active, sort_order
)
select
  legacy.organization_id,
  building.site_id,
  building.id,
  floor.id,
  area.id,
  template.id,
  coalesce(legacy.checklist_type, ''),
  legacy.name_en,
  nullif(legacy.name_ar, ''),
  case
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(clean|housekeep)' then 'cleaning'
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(hygiene|sanitary)' then 'hygiene'
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(mechanical|electrical|mep|maintenance|facilit)' then 'maintenance'
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(safety|fire)' then 'safety'
    when lower(coalesce(legacy.checklist_type, '') || ' ' || legacy.name_en)
      ~ '(soft service|prayer|pantry|office|corridor)' then 'soft_services'
    else 'other'
  end,
  legacy.id,
  legacy.is_active,
  0
from public.facility_buildings building
join public.sites legacy on legacy.id = building.legacy_site_id
join public.facility_floors floor
  on floor.building_id = building.id and floor.code = 'ALL'
join public.facility_areas area
  on area.floor_id = floor.id and area.code = 'LEGACY'
left join public.checklist_templates template
  on template.code = legacy.checklist_type
 and (
   template.organization_id is null
   or template.organization_id = legacy.organization_id
 )
on conflict (legacy_site_id) do update set
  template_id = excluded.template_id,
  template_code_snapshot = excluded.template_code_snapshot,
  name_en = excluded.name_en,
  name_ar = excluded.name_ar,
  service_type_code = excluded.service_type_code,
  is_active = excluded.is_active;

-- Preserve future legacy template version switches while Phase 2 still reads
-- the old sites table.
create or replace function public.sync_legacy_checklist_assignment_from_site()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_template_id uuid;
begin
  if new.building_code is null then
    return new;
  end if;

  select id into v_template_id
  from public.checklist_templates
  where code = new.checklist_type
    and (
      organization_id is null
      or organization_id = new.organization_id
    )
  limit 1;

  update public.checklist_assignments
  set template_id = v_template_id,
      template_code_snapshot = coalesce(new.checklist_type, ''),
      name_en = new.name_en,
      name_ar = nullif(new.name_ar, ''),
      is_active = new.is_active
  where legacy_site_id = new.id;

  return new;
end;
$$;

drop trigger if exists sites_sync_legacy_checklist_assignment on public.sites;
create trigger sites_sync_legacy_checklist_assignment
  after update of checklist_type, name_en, name_ar, is_active on public.sites
  for each row execute function public.sync_legacy_checklist_assignment_from_site();

-- Map historical inspections to the new canonical path. The immutable-history
-- trigger is suspended only for this additive identity backfill.
do $$
begin
  if exists (
    select 1 from pg_trigger
    where tgname = 'checklist_inspections_guard_mutation'
      and tgrelid = 'public.checklist_inspections'::regclass
      and not tgisinternal
  ) then
    execute 'alter table public.checklist_inspections disable trigger checklist_inspections_guard_mutation';
  end if;
  if exists (
    select 1 from pg_trigger
    where tgname = 'checklist_inspections_guard_terminal'
      and tgrelid = 'public.checklist_inspections'::regclass
      and not tgisinternal
  ) then
    execute 'alter table public.checklist_inspections disable trigger checklist_inspections_guard_terminal';
  end if;
end;
$$;

update public.checklist_inspections inspection
set checklist_assignment_id = assignment.id,
    building_id = assignment.building_id,
    floor_id = assignment.floor_id,
    area_id = assignment.area_id
from public.checklist_assignments assignment
where assignment.legacy_site_id = inspection.site_id
  and (
    inspection.checklist_assignment_id is null
    or inspection.building_id is null
    or inspection.floor_id is null
    or inspection.area_id is null
  );

do $$
begin
  if exists (
    select 1 from pg_trigger
    where tgname = 'checklist_inspections_guard_mutation'
      and tgrelid = 'public.checklist_inspections'::regclass
      and not tgisinternal
  ) then
    execute 'alter table public.checklist_inspections enable trigger checklist_inspections_guard_mutation';
  end if;
  if exists (
    select 1 from pg_trigger
    where tgname = 'checklist_inspections_guard_terminal'
      and tgrelid = 'public.checklist_inspections'::regclass
      and not tgisinternal
  ) then
    execute 'alter table public.checklist_inspections enable trigger checklist_inspections_guard_terminal';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Permission helpers
-- ---------------------------------------------------------------------------

create or replace function public.location_access_grant_is_current(
  p_valid_from timestamptz,
  p_valid_until timestamptz
)
returns boolean
language sql
stable
set search_path = public
as $$
  select (p_valid_from is null or p_valid_from <= now())
     and (p_valid_until is null or p_valid_until > now())
$$;

create or replace function public.location_scope_organization_id(
  p_organization_id uuid,
  p_zone_id uuid,
  p_site_id uuid,
  p_building_id uuid,
  p_floor_id uuid,
  p_area_id uuid
)
returns uuid
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select coalesce(
    p_organization_id,
    (select z.organization_id from public.zones z where z.id = p_zone_id),
    (select s.organization_id from public.sites s where s.id = p_site_id),
    (
      select s.organization_id
      from public.facility_buildings b
      join public.sites s on s.id = b.site_id
      where b.id = p_building_id
    ),
    (
      select s.organization_id
      from public.facility_floors f
      join public.facility_buildings b on b.id = f.building_id
      join public.sites s on s.id = b.site_id
      where f.id = p_floor_id
    ),
    (
      select s.organization_id
      from public.facility_areas a
      join public.facility_floors f on f.id = a.floor_id
      join public.facility_buildings b on b.id = f.building_id
      join public.sites s on s.id = b.site_id
      where a.id = p_area_id
    )
  )
$$;

create or replace function public.location_access_allows(
  p_organization_id uuid,
  p_zone_id uuid,
  p_site_id uuid,
  p_building_id uuid,
  p_floor_id uuid,
  p_area_id uuid,
  p_requirement text default 'read'
)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select
    public.is_platform_owner()
    or public.is_org_super_admin(p_organization_id)
    or (
      public.is_approved_active_user()
      and exists (
        select 1
        from public.user_location_access access_row
        where access_row.user_id = auth.uid()
          and public.location_access_grant_is_current(
            access_row.valid_from, access_row.valid_until
          )
          and case p_requirement
            when 'manage' then access_row.can_manage
            when 'write' then access_row.can_write
            else access_row.can_read
          end
          and (
            access_row.organization_id = p_organization_id
            or (p_zone_id is not null and access_row.zone_id = p_zone_id)
            or (p_site_id is not null and access_row.site_id = p_site_id)
            or (p_building_id is not null and access_row.building_id = p_building_id)
            or (p_floor_id is not null and access_row.floor_id = p_floor_id)
            or (p_area_id is not null and access_row.area_id = p_area_id)
          )
      )
    )
    or (
      public.is_approved_active_user()
      and p_site_id is not null
      and exists (
        select 1
        from public.user_site_access legacy_access
        left join public.facility_buildings legacy_building
          on legacy_building.id = p_building_id
        where legacy_access.user_id = auth.uid()
          and public.site_access_grant_is_current(
            legacy_access.valid_from, legacy_access.valid_until
          )
          and case p_requirement
            when 'manage' then legacy_access.can_manage
            when 'write' then legacy_access.can_write
            else legacy_access.can_read
          end
          and (
            legacy_access.site_id = p_site_id
            or legacy_access.site_id = legacy_building.legacy_site_id
          )
      )
    )
$$;

create or replace function public.checklist_service_access_allows(
  p_organization_id uuid,
  p_service_type_code text,
  p_requirement text default 'read'
)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select
    public.is_platform_owner()
    or public.is_org_super_admin(p_organization_id)
    or not exists (
      select 1
      from public.user_checklist_service_access any_access
      where any_access.user_id = auth.uid()
        and any_access.organization_id = p_organization_id
    )
    or exists (
      select 1
      from public.user_checklist_service_access service_access
      where service_access.user_id = auth.uid()
        and service_access.organization_id = p_organization_id
        and service_access.service_type_code = p_service_type_code
        and case p_requirement
          when 'manage' then service_access.can_manage
          when 'write' then service_access.can_write
          else service_access.can_read
        end
    )
$$;

create or replace function public.can_access_facility_building(
  p_building_id uuid,
  p_requirement text default 'read'
)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select public.location_access_allows(
    site.organization_id, site.zone_id, site.id,
    building.id, null, null, p_requirement
  )
  from public.facility_buildings building
  join public.sites site on site.id = building.site_id
  where building.id = p_building_id
$$;

create or replace function public.can_access_facility_floor(
  p_floor_id uuid,
  p_requirement text default 'read'
)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select public.location_access_allows(
    site.organization_id, site.zone_id, site.id,
    building.id, floor.id, null, p_requirement
  )
  from public.facility_floors floor
  join public.facility_buildings building on building.id = floor.building_id
  join public.sites site on site.id = building.site_id
  where floor.id = p_floor_id
$$;

create or replace function public.can_access_facility_area(
  p_area_id uuid,
  p_requirement text default 'read'
)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select public.location_access_allows(
    site.organization_id, site.zone_id, site.id,
    building.id, floor.id, area.id, p_requirement
  )
  from public.facility_areas area
  join public.facility_floors floor on floor.id = area.floor_id
  join public.facility_buildings building on building.id = floor.building_id
  join public.sites site on site.id = building.site_id
  where area.id = p_area_id
$$;

-- Keep new inspections dual-addressed while the existing apps still create
-- them with the legacy checklist-unit site id.
create or replace function public.hydrate_checklist_inspection_location()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_assignment public.checklist_assignments%rowtype;
begin
  if new.checklist_assignment_id is not null then
    select * into v_assignment
    from public.checklist_assignments
    where id = new.checklist_assignment_id;
  else
    select * into v_assignment
    from public.checklist_assignments
    where legacy_site_id = new.site_id
      and is_active
    order by sort_order, created_at
    limit 1;
  end if;

  if v_assignment.id is not null then
    new.checklist_assignment_id := v_assignment.id;
    new.building_id := v_assignment.building_id;
    new.floor_id := v_assignment.floor_id;
    new.area_id := v_assignment.area_id;
  end if;

  return new;
end;
$$;

drop trigger if exists checklist_inspections_hydrate_location
  on public.checklist_inspections;
create trigger checklist_inspections_hydrate_location
  before insert or update of site_id, checklist_assignment_id
  on public.checklist_inspections
  for each row execute function public.hydrate_checklist_inspection_location();

-- Mirror every legacy site grant into the canonical access tree. This keeps
-- Phase 1 compatible with the current Admin user-management screens.
insert into public.user_location_access (
  user_id, role, site_id, building_id,
  can_read, can_write, can_manage, valid_from, valid_until,
  legacy_user_site_access_id
)
select
  legacy_access.user_id,
  legacy_access.role,
  case when legacy_site.building_code is null then legacy_site.id else null end,
  case when legacy_site.building_code is not null then building.id else null end,
  legacy_access.can_read,
  legacy_access.can_write,
  legacy_access.can_manage,
  legacy_access.valid_from,
  legacy_access.valid_until,
  legacy_access.id
from public.user_site_access legacy_access
join public.sites legacy_site on legacy_site.id = legacy_access.site_id
left join public.facility_buildings building
  on building.legacy_site_id = legacy_site.id
where legacy_site.building_code is null or building.id is not null
on conflict (legacy_user_site_access_id) do update set
  role = excluded.role,
  site_id = excluded.site_id,
  building_id = excluded.building_id,
  can_read = excluded.can_read,
  can_write = excluded.can_write,
  can_manage = excluded.can_manage,
  valid_from = excluded.valid_from,
  valid_until = excluded.valid_until;

create or replace function public.sync_legacy_site_access_to_location_access()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_site public.sites%rowtype;
  v_building_id uuid;
begin
  if tg_op = 'DELETE' then
    delete from public.user_location_access
    where legacy_user_site_access_id = old.id;
    return old;
  end if;

  select * into v_site
  from public.sites
  where id = new.site_id;

  if v_site.id is null then
    return new;
  end if;

  if v_site.building_code is not null then
    select id into v_building_id
    from public.facility_buildings
    where legacy_site_id = v_site.id;
    if v_building_id is null then
      return new;
    end if;
  end if;

  insert into public.user_location_access (
    user_id, role, site_id, building_id,
    can_read, can_write, can_manage, valid_from, valid_until,
    legacy_user_site_access_id
  ) values (
    new.user_id,
    new.role,
    case when v_site.building_code is null then v_site.id else null end,
    case when v_site.building_code is not null then v_building_id else null end,
    new.can_read,
    new.can_write,
    new.can_manage,
    new.valid_from,
    new.valid_until,
    new.id
  )
  on conflict (legacy_user_site_access_id) do update set
    user_id = excluded.user_id,
    role = excluded.role,
    site_id = excluded.site_id,
    building_id = excluded.building_id,
    can_read = excluded.can_read,
    can_write = excluded.can_write,
    can_manage = excluded.can_manage,
    valid_from = excluded.valid_from,
    valid_until = excluded.valid_until;

  return new;
end;
$$;

drop trigger if exists user_site_access_sync_location_access
  on public.user_site_access;
create trigger user_site_access_sync_location_access
  after insert or update or delete on public.user_site_access
  for each row execute function public.sync_legacy_site_access_to_location_access();

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------

alter table public.facility_buildings enable row level security;
alter table public.facility_floors enable row level security;
alter table public.facility_areas enable row level security;
alter table public.checklist_service_types enable row level security;
alter table public.checklist_assignments enable row level security;
alter table public.user_location_access enable row level security;
alter table public.user_checklist_service_access enable row level security;

revoke all on public.facility_buildings from anon;
revoke all on public.facility_floors from anon;
revoke all on public.facility_areas from anon;
revoke all on public.checklist_service_types from anon;
revoke all on public.checklist_assignments from anon;
revoke all on public.user_location_access from anon;
revoke all on public.user_checklist_service_access from anon;

grant select, insert, update, delete on public.facility_buildings to authenticated;
grant select, insert, update, delete on public.facility_floors to authenticated;
grant select, insert, update, delete on public.facility_areas to authenticated;
grant select on public.checklist_service_types to authenticated;
grant select, insert, update, delete on public.checklist_assignments to authenticated;
grant select, insert, update, delete on public.user_location_access to authenticated;
grant select, insert, update, delete on public.user_checklist_service_access to authenticated;

drop policy if exists facility_buildings_select on public.facility_buildings;
create policy facility_buildings_select
  on public.facility_buildings for select to authenticated
  using (public.can_access_facility_building(id, 'read'));

drop policy if exists facility_buildings_insert on public.facility_buildings;
create policy facility_buildings_insert
  on public.facility_buildings for insert to authenticated
  with check (
    public.location_access_allows(
      (select s.organization_id from public.sites s where s.id = site_id),
      (select s.zone_id from public.sites s where s.id = site_id),
      site_id, null, null, null, 'manage'
    )
  );

drop policy if exists facility_buildings_update on public.facility_buildings;
create policy facility_buildings_update
  on public.facility_buildings for update to authenticated
  using (public.can_access_facility_building(id, 'manage'))
  with check (
    public.location_access_allows(
      (select s.organization_id from public.sites s where s.id = site_id),
      (select s.zone_id from public.sites s where s.id = site_id),
      site_id, null, null, null, 'manage'
    )
  );

drop policy if exists facility_buildings_delete on public.facility_buildings;
create policy facility_buildings_delete
  on public.facility_buildings for delete to authenticated
  using (public.can_access_facility_building(id, 'manage'));

drop policy if exists facility_floors_select on public.facility_floors;
create policy facility_floors_select
  on public.facility_floors for select to authenticated
  using (public.can_access_facility_floor(id, 'read'));

drop policy if exists facility_floors_insert on public.facility_floors;
create policy facility_floors_insert
  on public.facility_floors for insert to authenticated
  with check (public.can_access_facility_building(building_id, 'manage'));

drop policy if exists facility_floors_update on public.facility_floors;
create policy facility_floors_update
  on public.facility_floors for update to authenticated
  using (public.can_access_facility_floor(id, 'manage'))
  with check (public.can_access_facility_building(building_id, 'manage'));

drop policy if exists facility_floors_delete on public.facility_floors;
create policy facility_floors_delete
  on public.facility_floors for delete to authenticated
  using (public.can_access_facility_floor(id, 'manage'));

drop policy if exists facility_areas_select on public.facility_areas;
create policy facility_areas_select
  on public.facility_areas for select to authenticated
  using (public.can_access_facility_area(id, 'read'));

drop policy if exists facility_areas_insert on public.facility_areas;
create policy facility_areas_insert
  on public.facility_areas for insert to authenticated
  with check (public.can_access_facility_floor(floor_id, 'manage'));

drop policy if exists facility_areas_update on public.facility_areas;
create policy facility_areas_update
  on public.facility_areas for update to authenticated
  using (public.can_access_facility_area(id, 'manage'))
  with check (public.can_access_facility_floor(floor_id, 'manage'));

drop policy if exists facility_areas_delete on public.facility_areas;
create policy facility_areas_delete
  on public.facility_areas for delete to authenticated
  using (public.can_access_facility_area(id, 'manage'));

drop policy if exists checklist_service_types_select
  on public.checklist_service_types;
create policy checklist_service_types_select
  on public.checklist_service_types for select to authenticated
  using (public.is_approved_active_user() or public.is_platform_owner());

drop policy if exists checklist_assignments_select
  on public.checklist_assignments;
create policy checklist_assignments_select
  on public.checklist_assignments for select to authenticated
  using (
    public.location_access_allows(
      organization_id,
      (select s.zone_id from public.sites s where s.id = site_id),
      site_id, building_id, floor_id, area_id, 'read'
    )
    and public.checklist_service_access_allows(
      organization_id, service_type_code, 'read'
    )
  );

drop policy if exists checklist_assignments_insert
  on public.checklist_assignments;
create policy checklist_assignments_insert
  on public.checklist_assignments for insert to authenticated
  with check (
    public.can_access_facility_area(area_id, 'manage')
    and public.checklist_service_access_allows(
      organization_id, service_type_code, 'manage'
    )
  );

drop policy if exists checklist_assignments_update
  on public.checklist_assignments;
create policy checklist_assignments_update
  on public.checklist_assignments for update to authenticated
  using (public.can_access_facility_area(area_id, 'manage'))
  with check (
    public.can_access_facility_area(area_id, 'manage')
    and public.checklist_service_access_allows(
      organization_id, service_type_code, 'manage'
    )
  );

drop policy if exists checklist_assignments_delete
  on public.checklist_assignments;
create policy checklist_assignments_delete
  on public.checklist_assignments for delete to authenticated
  using (public.can_access_facility_area(area_id, 'manage'));

drop policy if exists user_location_access_select
  on public.user_location_access;
create policy user_location_access_select
  on public.user_location_access for select to authenticated
  using (
    user_id = auth.uid()
    or public.is_platform_owner()
    or public.is_org_super_admin(
      public.location_scope_organization_id(
        organization_id, zone_id, site_id, building_id, floor_id, area_id
      )
    )
  );

drop policy if exists user_location_access_manage
  on public.user_location_access;
create policy user_location_access_manage
  on public.user_location_access for all to authenticated
  using (
    public.is_platform_owner()
    or public.is_org_super_admin(
      public.location_scope_organization_id(
        organization_id, zone_id, site_id, building_id, floor_id, area_id
      )
    )
  )
  with check (
    public.is_platform_owner()
    or public.is_org_super_admin(
      public.location_scope_organization_id(
        organization_id, zone_id, site_id, building_id, floor_id, area_id
      )
    )
  );

drop policy if exists user_checklist_service_access_select
  on public.user_checklist_service_access;
create policy user_checklist_service_access_select
  on public.user_checklist_service_access for select to authenticated
  using (
    user_id = auth.uid()
    or public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  );

drop policy if exists user_checklist_service_access_manage
  on public.user_checklist_service_access;
create policy user_checklist_service_access_manage
  on public.user_checklist_service_access for all to authenticated
  using (
    public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  )
  with check (
    public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  );

-- ---------------------------------------------------------------------------
-- One backend query for the permission-aware filters used by CheckIn/CheckView.
-- It returns only checklist leaves the current user can actually access.
-- ---------------------------------------------------------------------------

create or replace function public.list_my_checklist_location_scope(
  p_requirement text default 'read'
)
returns table (
  organization_id uuid,
  organization_name_en text,
  organization_name_ar text,
  zone_id uuid,
  zone_name_en text,
  zone_name_ar text,
  site_id uuid,
  site_name_en text,
  site_name_ar text,
  building_id uuid,
  building_code text,
  building_name_en text,
  building_name_ar text,
  floor_id uuid,
  floor_code text,
  floor_name_en text,
  floor_name_ar text,
  area_id uuid,
  area_code text,
  area_name_en text,
  area_name_ar text,
  area_type text,
  assignment_id uuid,
  checklist_name_en text,
  checklist_name_ar text,
  template_id uuid,
  service_type_code text,
  service_type_name_en text,
  service_type_name_ar text,
  legacy_site_id uuid
)
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select
    organization.id,
    organization.name_en,
    organization.name_ar,
    zone.id,
    zone.name_en,
    zone.name_ar,
    site.id,
    site.name_en,
    site.name_ar,
    building.id,
    building.code,
    building.name_en,
    building.name_ar,
    floor.id,
    floor.code,
    floor.name_en,
    floor.name_ar,
    area.id,
    area.code,
    area.name_en,
    area.name_ar,
    area.area_type,
    assignment.id,
    assignment.name_en,
    assignment.name_ar,
    assignment.template_id,
    assignment.service_type_code,
    service_type.name_en,
    service_type.name_ar,
    assignment.legacy_site_id
  from public.checklist_assignments assignment
  join public.organizations organization
    on organization.id = assignment.organization_id
  join public.sites site
    on site.id = assignment.site_id
  left join public.zones zone
    on zone.id = site.zone_id
  join public.facility_buildings building
    on building.id = assignment.building_id
  join public.facility_floors floor
    on floor.id = assignment.floor_id
  join public.facility_areas area
    on area.id = assignment.area_id
  join public.checklist_service_types service_type
    on service_type.code = assignment.service_type_code
  where p_requirement in ('read', 'write', 'manage')
    and organization.is_active
    and site.is_active
    and building.is_active
    and floor.is_active
    and area.is_active
    and assignment.is_active
    and service_type.is_active
    and public.location_access_allows(
      organization.id, zone.id, site.id,
      building.id, floor.id, area.id, p_requirement
    )
    and public.checklist_service_access_allows(
      organization.id, assignment.service_type_code, p_requirement
    )
  order by
    organization.name_en,
    coalesce(zone.sort_order, 0),
    site.name_en,
    building.sort_order,
    floor.sort_order,
    area.sort_order,
    assignment.sort_order,
    assignment.name_en
$$;

revoke all on function public.list_my_checklist_location_scope(text)
  from public, anon;
grant execute on function public.list_my_checklist_location_scope(text)
  to authenticated;

grant execute on function public.location_scope_organization_id(
  uuid, uuid, uuid, uuid, uuid, uuid
) to authenticated;
grant execute on function public.location_access_allows(
  uuid, uuid, uuid, uuid, uuid, uuid, text
) to authenticated;
grant execute on function public.checklist_service_access_allows(
  uuid, text, text
) to authenticated;
grant execute on function public.can_access_facility_building(uuid, text)
  to authenticated;
grant execute on function public.can_access_facility_floor(uuid, text)
  to authenticated;
grant execute on function public.can_access_facility_area(uuid, text)
  to authenticated;

comment on table public.facility_buildings is
  'Canonical building level. Sites are no longer overloaded as buildings.';
comment on table public.facility_floors is
  'Canonical floor level under a facility building.';
comment on table public.facility_areas is
  'Canonical operational area level (washroom, pantry, plant room, etc.).';
comment on table public.checklist_assignments is
  'Leaf of the location tree: a checklist/template assigned to one area.';
comment on table public.user_location_access is
  'Hierarchical permission grant at exactly one location scope; inherited downward.';
comment on table public.user_checklist_service_access is
  'Optional organization-scoped restriction to checklist service types.';
