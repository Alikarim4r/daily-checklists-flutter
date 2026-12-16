-- Restore temporary-grant validity and parent-site inheritance after the
-- self-service subscription guard redefined the legacy site access helpers.
-- Platform owner remains an explicit bypass; every other path is gated by the
-- target organization's active subscription policy.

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
      from public.sites target
      where target.id = p_site_id
        and public.organization_subscription_allows_access(target.organization_id)
        and (
          public.is_org_super_admin(target.organization_id)
          or (
            public.is_approved_active_user()
            and exists (
              select 1
              from public.user_site_access access_row
              where access_row.user_id = auth.uid()
                and access_row.can_read
                and public.site_access_grant_is_current(
                  access_row.valid_from, access_row.valid_until
                )
                and (
                  access_row.site_id = p_site_id
                  or (
                    target.parent_site_id is not null
                    and access_row.site_id = target.parent_site_id
                  )
                )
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
      from public.sites target
      where target.id = p_site_id
        and public.organization_subscription_allows_access(target.organization_id)
        and (
          public.is_org_super_admin(target.organization_id)
          or (
            public.is_approved_active_user()
            and exists (
              select 1
              from public.user_site_access access_row
              where access_row.user_id = auth.uid()
                and access_row.can_write
                and public.site_access_grant_is_current(
                  access_row.valid_from, access_row.valid_until
                )
                and (
                  access_row.site_id = p_site_id
                  or (
                    target.parent_site_id is not null
                    and access_row.site_id = target.parent_site_id
                  )
                )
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
      from public.sites target
      where target.id = p_site_id
        and public.organization_subscription_allows_access(target.organization_id)
        and (
          public.is_org_super_admin(target.organization_id)
          or (
            public.is_approved_active_user()
            and public.is_site_admin()
            and exists (
              select 1
              from public.user_site_access access_row
              where access_row.user_id = auth.uid()
                and access_row.can_manage
                and public.site_access_grant_is_current(
                  access_row.valid_from, access_row.valid_until
                )
                and (
                  access_row.site_id = p_site_id
                  or (
                    target.parent_site_id is not null
                    and access_row.site_id = target.parent_site_id
                  )
                )
            )
          )
        )
    )
$$;

revoke all on function public.has_site_access(uuid) from public, anon;
revoke all on function public.can_write_site(uuid) from public, anon;
revoke all on function public.can_manage_site(uuid) from public, anon;

grant execute on function public.has_site_access(uuid) to authenticated;
grant execute on function public.can_write_site(uuid) to authenticated;
grant execute on function public.can_manage_site(uuid) to authenticated;
