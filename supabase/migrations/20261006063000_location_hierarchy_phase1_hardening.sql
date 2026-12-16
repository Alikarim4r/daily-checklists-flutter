-- Phase 1 hardening: lock helper execution and remove overlapping RLS policies.

-- Trigger-only functions must never be callable as RPCs.
revoke all on function public.validate_checklist_assignment_hierarchy()
  from public, anon, authenticated;
revoke all on function public.sync_legacy_checklist_assignment_from_site()
  from public, anon, authenticated;
revoke all on function public.hydrate_checklist_inspection_location()
  from public, anon, authenticated;
revoke all on function public.sync_legacy_site_access_to_location_access()
  from public, anon, authenticated;

-- Policy/RPC helpers are authenticated-only.
revoke all on function public.location_access_grant_is_current(timestamptz, timestamptz)
  from public, anon;
grant execute on function public.location_access_grant_is_current(timestamptz, timestamptz)
  to authenticated;

revoke all on function public.location_scope_organization_id(
  uuid, uuid, uuid, uuid, uuid, uuid
) from public, anon;
grant execute on function public.location_scope_organization_id(
  uuid, uuid, uuid, uuid, uuid, uuid
) to authenticated;

revoke all on function public.location_access_allows(
  uuid, uuid, uuid, uuid, uuid, uuid, text
) from public, anon;
grant execute on function public.location_access_allows(
  uuid, uuid, uuid, uuid, uuid, uuid, text
) to authenticated;

revoke all on function public.checklist_service_access_allows(uuid, text, text)
  from public, anon;
grant execute on function public.checklist_service_access_allows(uuid, text, text)
  to authenticated;

revoke all on function public.can_access_facility_building(uuid, text)
  from public, anon;
grant execute on function public.can_access_facility_building(uuid, text)
  to authenticated;

revoke all on function public.can_access_facility_floor(uuid, text)
  from public, anon;
grant execute on function public.can_access_facility_floor(uuid, text)
  to authenticated;

revoke all on function public.can_access_facility_area(uuid, text)
  from public, anon;
grant execute on function public.can_access_facility_area(uuid, text)
  to authenticated;

revoke all on function public.list_my_checklist_location_scope(text)
  from public, anon;
grant execute on function public.list_my_checklist_location_scope(text)
  to authenticated;

-- Avoid overlapping permissive SELECT policies and cache auth.uid() once.
drop policy if exists user_location_access_select
  on public.user_location_access;
drop policy if exists user_location_access_manage
  on public.user_location_access;

create policy user_location_access_select
  on public.user_location_access for select to authenticated
  using (
    user_id = (select auth.uid())
    or public.is_platform_owner()
    or public.is_org_super_admin(
      public.location_scope_organization_id(
        organization_id, zone_id, site_id, building_id, floor_id, area_id
      )
    )
  );

create policy user_location_access_insert
  on public.user_location_access for insert to authenticated
  with check (
    public.is_platform_owner()
    or public.is_org_super_admin(
      public.location_scope_organization_id(
        organization_id, zone_id, site_id, building_id, floor_id, area_id
      )
    )
  );

create policy user_location_access_update
  on public.user_location_access for update to authenticated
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

create policy user_location_access_delete
  on public.user_location_access for delete to authenticated
  using (
    public.is_platform_owner()
    or public.is_org_super_admin(
      public.location_scope_organization_id(
        organization_id, zone_id, site_id, building_id, floor_id, area_id
      )
    )
  );

drop policy if exists user_checklist_service_access_select
  on public.user_checklist_service_access;
drop policy if exists user_checklist_service_access_manage
  on public.user_checklist_service_access;

create policy user_checklist_service_access_select
  on public.user_checklist_service_access for select to authenticated
  using (
    user_id = (select auth.uid())
    or public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  );

create policy user_checklist_service_access_insert
  on public.user_checklist_service_access for insert to authenticated
  with check (
    public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  );

create policy user_checklist_service_access_update
  on public.user_checklist_service_access for update to authenticated
  using (
    public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  )
  with check (
    public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  );

create policy user_checklist_service_access_delete
  on public.user_checklist_service_access for delete to authenticated
  using (
    public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  );

-- FK lookup indexes for grant-management and cascades.
create index if not exists user_location_access_organization_idx
  on public.user_location_access (organization_id)
  where organization_id is not null;
create index if not exists user_location_access_zone_idx
  on public.user_location_access (zone_id)
  where zone_id is not null;
create index if not exists user_location_access_site_idx
  on public.user_location_access (site_id)
  where site_id is not null;
create index if not exists user_location_access_building_idx
  on public.user_location_access (building_id)
  where building_id is not null;
create index if not exists user_location_access_floor_idx
  on public.user_location_access (floor_id)
  where floor_id is not null;
create index if not exists user_location_access_area_idx
  on public.user_location_access (area_id)
  where area_id is not null;

create index if not exists user_checklist_service_access_org_idx
  on public.user_checklist_service_access (organization_id);
create index if not exists user_checklist_service_access_service_idx
  on public.user_checklist_service_access (service_type_code);
