-- Phase 3 hardening: self-service companies require a server-verified
-- subscription for operational access. Legacy/non-self-service organizations
-- remain unaffected.

create or replace function public.organization_subscription_allows_access(
  p_organization_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select
    p_organization_id is not null
    and exists (
      select 1
      from public.organizations o
      where o.id = p_organization_id
        and (
          not o.self_service
          or exists (
            select 1
            from public.organization_subscriptions s
            where s.organization_id = o.id
              and s.subscription_state in ('active', 'grace_period')
              and (s.expires_at is null or s.expires_at > now())
          )
        )
    )
$$;

revoke all on function public.organization_subscription_allows_access(uuid)
  from public, anon;
grant execute on function public.organization_subscription_allows_access(uuid)
  to authenticated;

create or replace function public.is_super_admin()
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.role = 'super_admin'
      and p.is_active = true
      and p.approval_status = 'approved'
      and not public.is_platform_owner()
      and public.organization_subscription_allows_access(
        p.home_organization_id
      )
  )
$$;

create or replace function public.is_site_admin()
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.role = 'site_admin'
      and p.is_active = true
      and p.approval_status = 'approved'
      and public.organization_subscription_allows_access(
        p.home_organization_id
      )
  )
$$;

-- Company identity remains readable while billing is inactive so the app can
-- show the correct company and subscription recovery UI.
create or replace function public.can_access_organization(
  p_organization_id uuid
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
    or exists (
      select 1
      from public.profiles p
      where p.id = auth.uid()
        and p.is_active = true
        and p.approval_status = 'approved'
        and p.home_organization_id = p_organization_id
    )
    or (
      public.organization_subscription_allows_access(p_organization_id)
      and exists (
        select 1
        from public.user_site_access usa
        join public.sites s on s.id = usa.site_id
        where usa.user_id = auth.uid()
          and s.organization_id = p_organization_id
          and usa.can_read = true
      )
    )
$$;

create or replace function public.has_site_access(p_site_id uuid)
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
      from public.sites s
      where s.id = p_site_id
        and public.organization_subscription_allows_access(s.organization_id)
        and (
          public.is_org_super_admin(s.organization_id)
          or (
            public.is_approved_active_user()
            and exists (
              select 1
              from public.user_site_access usa
              where usa.user_id = auth.uid()
                and usa.site_id = p_site_id
                and usa.can_read = true
            )
          )
        )
    )
$$;

create or replace function public.can_write_site(p_site_id uuid)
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
      from public.sites s
      where s.id = p_site_id
        and public.organization_subscription_allows_access(s.organization_id)
        and (
          public.is_org_super_admin(s.organization_id)
          or (
            public.is_approved_active_user()
            and exists (
              select 1
              from public.user_site_access usa
              where usa.user_id = auth.uid()
                and usa.site_id = p_site_id
                and usa.can_write = true
            )
          )
        )
    )
$$;

create or replace function public.can_manage_site(p_site_id uuid)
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
      from public.sites s
      where s.id = p_site_id
        and public.organization_subscription_allows_access(s.organization_id)
        and (
          public.is_org_super_admin(s.organization_id)
          or (
            public.is_approved_active_user()
            and public.is_site_admin()
            and exists (
              select 1
              from public.user_site_access usa
              where usa.user_id = auth.uid()
                and usa.site_id = p_site_id
                and usa.can_manage = true
            )
          )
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
    or (
      public.organization_subscription_allows_access(p_organization_id)
      and (
        public.is_org_super_admin(p_organization_id)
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
                or (
                  p_building_id is not null
                  and access_row.building_id = p_building_id
                )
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
    or (
      public.organization_subscription_allows_access(p_organization_id)
      and (
        public.is_org_super_admin(p_organization_id)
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
      )
    )
$$;

grant execute on function public.is_super_admin() to authenticated;
grant execute on function public.is_site_admin() to authenticated;
grant execute on function public.can_access_organization(uuid) to authenticated;
grant execute on function public.has_site_access(uuid) to authenticated;
grant execute on function public.can_write_site(uuid) to authenticated;
grant execute on function public.can_manage_site(uuid) to authenticated;
grant execute on function public.location_access_allows(
  uuid,uuid,uuid,uuid,uuid,uuid,text
) to authenticated;
grant execute on function public.checklist_service_access_allows(
  uuid,text,text
) to authenticated;
