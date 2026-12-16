-- v1.5.0 canonical user access administration.
-- Organization owners manage roles/scopes without falling back to legacy site grants.

create or replace function public.list_manageable_location_scopes(
  p_organization_id uuid default null
)
returns table (
  scope_type text,
  scope_id uuid,
  name_en text,
  name_ar text,
  path_en text,
  path_ar text,
  sort_rank integer
)
language plpgsql
stable
security definer
set search_path = public
set row_security = off
as $$
declare
  v_actor public.profiles%rowtype;
  v_org uuid;
begin
  select * into v_actor
  from public.profiles
  where id = auth.uid()
    and is_active
    and approval_status = 'approved';

  if not found then
    raise exception 'Active profile required';
  end if;

  if public.is_platform_owner() then
    v_org := coalesce(p_organization_id, v_actor.home_organization_id);
  else
    v_org := v_actor.home_organization_id;
    if not public.is_org_super_admin(v_org) then
      raise exception 'Only an organization owner can manage location access';
    end if;
    if p_organization_id is not null and p_organization_id <> v_org then
      raise exception 'Cannot manage another organization';
    end if;
  end if;

  if v_org is null then
    raise exception 'Organization is required';
  end if;

  return query
  select
    'organization'::text,
    organization.id,
    organization.name_en,
    organization.name_ar,
    organization.name_en,
    coalesce(nullif(organization.name_ar, ''), organization.name_en),
    0
  from public.organizations organization
  where organization.id = v_org

  union all

  select
    'site'::text,
    site.id,
    site.name_en,
    site.name_ar,
    site.name_en,
    coalesce(nullif(site.name_ar, ''), site.name_en),
    10
  from public.sites site
  where site.organization_id = v_org
    and site.parent_site_id is null
    and site.is_active

  union all

  select
    'building'::text,
    building.id,
    building.name_en,
    building.name_ar,
    site.name_en || ' → ' || building.code || ' · ' || building.name_en,
    coalesce(nullif(site.name_ar, ''), site.name_en)
      || ' ← ' || building.code || ' · '
      || coalesce(nullif(building.name_ar, ''), building.name_en),
    20
  from public.facility_buildings building
  join public.sites site on site.id = building.site_id
  where site.organization_id = v_org
    and site.is_active
    and building.is_active

  union all

  select
    'floor'::text,
    floor.id,
    floor.name_en,
    floor.name_ar,
    site.name_en || ' → ' || building.code || ' → '
      || floor.code || ' · ' || floor.name_en,
    coalesce(nullif(site.name_ar, ''), site.name_en)
      || ' ← ' || building.code || ' ← '
      || floor.code || ' · '
      || coalesce(nullif(floor.name_ar, ''), floor.name_en),
    30
  from public.facility_floors floor
  join public.facility_buildings building on building.id = floor.building_id
  join public.sites site on site.id = building.site_id
  where site.organization_id = v_org
    and site.is_active
    and building.is_active
    and floor.is_active

  union all

  select
    'area'::text,
    area.id,
    area.name_en,
    area.name_ar,
    site.name_en || ' → ' || building.code || ' → '
      || floor.code || ' → ' || area.code || ' · ' || area.name_en,
    coalesce(nullif(site.name_ar, ''), site.name_en)
      || ' ← ' || building.code || ' ← '
      || floor.code || ' ← ' || area.code || ' · '
      || coalesce(nullif(area.name_ar, ''), area.name_en),
    40
  from public.facility_areas area
  join public.facility_floors floor on floor.id = area.floor_id
  join public.facility_buildings building on building.id = floor.building_id
  join public.sites site on site.id = building.site_id
  where site.organization_id = v_org
    and site.is_active
    and building.is_active
    and floor.is_active
    and area.is_active

  order by sort_rank, path_en;
end;
$$;

revoke all on function public.list_manageable_location_scopes(uuid)
  from public, anon;
grant execute on function public.list_manageable_location_scopes(uuid)
  to authenticated;

create or replace function public.list_user_location_access_v15(
  p_user_id uuid,
  p_organization_id uuid default null
)
returns table (
  access_id uuid,
  scope_type text,
  scope_id uuid,
  role public.user_role,
  can_read boolean,
  can_write boolean,
  can_manage boolean,
  valid_from timestamptz,
  valid_until timestamptz
)
language plpgsql
stable
security definer
set search_path = public
set row_security = off
as $$
declare
  v_actor public.profiles%rowtype;
  v_target public.profiles%rowtype;
  v_org uuid;
begin
  select * into v_actor
  from public.profiles
  where id = auth.uid()
    and is_active
    and approval_status = 'approved';

  if not found then
    raise exception 'Active profile required';
  end if;

  select * into v_target
  from public.profiles
  where id = p_user_id;

  if not found then
    raise exception 'User not found';
  end if;

  if public.is_platform_owner() then
    v_org := coalesce(
      p_organization_id,
      v_target.home_organization_id,
      v_actor.home_organization_id
    );
  else
    v_org := v_actor.home_organization_id;
    if not public.is_org_super_admin(v_org) then
      raise exception 'Only an organization owner can manage location access';
    end if;
    if v_target.home_organization_id is distinct from v_org then
      raise exception 'User belongs to another organization';
    end if;
  end if;

  return query
  select
    access_row.id,
    case
      when access_row.organization_id is not null then 'organization'
      when access_row.site_id is not null then 'site'
      when access_row.building_id is not null then 'building'
      when access_row.floor_id is not null then 'floor'
      when access_row.area_id is not null then 'area'
      when access_row.zone_id is not null then 'zone'
      else 'unknown'
    end,
    coalesce(
      access_row.organization_id,
      access_row.site_id,
      access_row.building_id,
      access_row.floor_id,
      access_row.area_id,
      access_row.zone_id
    ),
    access_row.role,
    access_row.can_read,
    access_row.can_write,
    access_row.can_manage,
    access_row.valid_from,
    access_row.valid_until
  from public.user_location_access access_row
  where access_row.user_id = p_user_id
    and public.location_scope_organization_id(
      access_row.organization_id,
      access_row.zone_id,
      access_row.site_id,
      access_row.building_id,
      access_row.floor_id,
      access_row.area_id
    ) = v_org
  order by access_row.created_at;
end;
$$;

revoke all on function public.list_user_location_access_v15(uuid, uuid)
  from public, anon;
grant execute on function public.list_user_location_access_v15(uuid, uuid)
  to authenticated;

create or replace function public.replace_user_location_access_v15(
  p_user_id uuid,
  p_role public.user_role,
  p_scopes jsonb,
  p_organization_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_actor public.profiles%rowtype;
  v_target public.profiles%rowtype;
  v_org uuid;
  v_scope jsonb;
  v_type text;
  v_id uuid;
  v_scope_org uuid;
  v_can_write boolean;
  v_can_manage boolean;
begin
  if jsonb_typeof(p_scopes) <> 'array'
     or jsonb_array_length(p_scopes) = 0 then
    raise exception 'At least one access scope is required';
  end if;

  if p_role not in ('super_admin','site_admin','technician','viewer') then
    raise exception 'Unsupported user role';
  end if;

  select * into v_actor
  from public.profiles
  where id = auth.uid()
    and is_active
    and approval_status = 'approved';

  if not found then
    raise exception 'Active profile required';
  end if;

  select * into v_target
  from public.profiles
  where id = p_user_id;

  if not found then
    raise exception 'User not found';
  end if;

  if v_target.is_platform_owner then
    raise exception 'Platform owner access cannot be changed here';
  end if;

  if public.is_platform_owner() then
    v_org := coalesce(
      p_organization_id,
      v_target.home_organization_id,
      v_actor.home_organization_id
    );
  else
    v_org := v_actor.home_organization_id;
    if not public.is_org_super_admin(v_org) then
      raise exception 'Only an organization owner can manage location access';
    end if;
    if v_target.home_organization_id is distinct from v_org then
      raise exception 'User belongs to another organization';
    end if;
  end if;

  if v_org is null then
    raise exception 'Organization is required';
  end if;

  -- Remove legacy grants in this organization. Their mirror rows are deleted
  -- automatically by the existing sync trigger.
  delete from public.user_site_access legacy_access
  using public.sites site
  where legacy_access.user_id = p_user_id
    and site.id = legacy_access.site_id
    and site.organization_id = v_org;

  -- Remove all remaining canonical/zone grants for this organization before
  -- inserting the authoritative selection from CheckAdmin.
  delete from public.user_location_access access_row
  where access_row.user_id = p_user_id
    and public.location_scope_organization_id(
      access_row.organization_id,
      access_row.zone_id,
      access_row.site_id,
      access_row.building_id,
      access_row.floor_id,
      access_row.area_id
    ) = v_org;

  v_can_write := p_role in ('super_admin','site_admin','technician');
  v_can_manage := p_role in ('super_admin','site_admin');

  for v_scope in select value from jsonb_array_elements(p_scopes)
  loop
    v_type := lower(trim(coalesce(v_scope->>'type', '')));
    begin
      v_id := (v_scope->>'id')::uuid;
    exception when others then
      raise exception 'Invalid access scope id';
    end;

    if v_type = 'organization' then
      v_scope_org := v_id;
      if v_scope_org <> v_org then
        raise exception 'Organization scope mismatch';
      end if;
      insert into public.user_location_access(
        user_id, role, organization_id,
        can_read, can_write, can_manage
      ) values (
        p_user_id, p_role, v_id,
        true, v_can_write, v_can_manage
      );

    elsif v_type = 'site' then
      select organization_id into v_scope_org
      from public.sites where id = v_id;
      if v_scope_org is distinct from v_org then
        raise exception 'Site is outside the organization';
      end if;
      insert into public.user_location_access(
        user_id, role, site_id,
        can_read, can_write, can_manage
      ) values (
        p_user_id, p_role, v_id,
        true, v_can_write, v_can_manage
      );

    elsif v_type = 'building' then
      select public.location_scope_organization_id(
        null, null, null, v_id, null, null
      ) into v_scope_org;
      if v_scope_org is distinct from v_org then
        raise exception 'Building is outside the organization';
      end if;
      insert into public.user_location_access(
        user_id, role, building_id,
        can_read, can_write, can_manage
      ) values (
        p_user_id, p_role, v_id,
        true, v_can_write, v_can_manage
      );

    elsif v_type = 'floor' then
      select public.location_scope_organization_id(
        null, null, null, null, v_id, null
      ) into v_scope_org;
      if v_scope_org is distinct from v_org then
        raise exception 'Floor is outside the organization';
      end if;
      insert into public.user_location_access(
        user_id, role, floor_id,
        can_read, can_write, can_manage
      ) values (
        p_user_id, p_role, v_id,
        true, v_can_write, v_can_manage
      );

    elsif v_type = 'area' then
      select public.location_scope_organization_id(
        null, null, null, null, null, v_id
      ) into v_scope_org;
      if v_scope_org is distinct from v_org then
        raise exception 'Area is outside the organization';
      end if;
      insert into public.user_location_access(
        user_id, role, area_id,
        can_read, can_write, can_manage
      ) values (
        p_user_id, p_role, v_id,
        true, v_can_write, v_can_manage
      );

    else
      raise exception 'Unsupported access scope type';
    end if;
  end loop;

  update public.profiles
  set role = p_role,
      home_organization_id = v_org,
      updated_at = now()
  where id = p_user_id;
end;
$$;

revoke all on function public.replace_user_location_access_v15(
  uuid, public.user_role, jsonb, uuid
) from public, anon;
grant execute on function public.replace_user_location_access_v15(
  uuid, public.user_role, jsonb, uuid
) to authenticated;

comment on function public.replace_user_location_access_v15(
  uuid, public.user_role, jsonb, uuid
) is
  'Authoritative v1.5 role and hierarchy access replacement used by CheckAdmin.';
