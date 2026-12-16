-- v1.5.0 compatibility bridge: canonical hierarchy grants must authorize the
-- existing site-oriented CheckIn/CheckView paths during the transition.

create or replace function public.canonical_or_legacy_site_access_allows(
  p_site_id uuid,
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
    or exists (
      select 1
      from public.sites target
      where target.id = p_site_id
        and public.organization_subscription_allows_access(target.organization_id)
        and (
          public.is_org_super_admin(target.organization_id)
          or (
            public.is_approved_active_user()
            and (p_requirement <> 'manage' or public.is_site_admin())
            and (
              -- Legacy grants remain valid during the migration window.
              exists (
                select 1
                from public.user_site_access legacy_access
                where legacy_access.user_id = auth.uid()
                  and public.site_access_grant_is_current(
                    legacy_access.valid_from,
                    legacy_access.valid_until
                  )
                  and case p_requirement
                    when 'manage' then legacy_access.can_manage
                    when 'write' then legacy_access.can_write
                    else legacy_access.can_read
                  end
                  and (
                    legacy_access.site_id = target.id
                    or (
                      target.parent_site_id is not null
                      and legacy_access.site_id = target.parent_site_id
                    )
                  )
              )
              -- A grant on the real Site node authorizes the legacy site path.
              or public.location_access_allows(
                target.organization_id,
                target.zone_id,
                coalesce(target.parent_site_id, target.id),
                null,
                null,
                null,
                p_requirement
              )
              -- Exact canonical assignment path for an imported checklist unit.
              or exists (
                select 1
                from public.checklist_assignments assignment
                where assignment.legacy_site_id = target.id
                  and assignment.is_active
                  and public.location_access_allows(
                    assignment.organization_id,
                    target.zone_id,
                    assignment.site_id,
                    assignment.building_id,
                    assignment.floor_id,
                    assignment.area_id,
                    p_requirement
                  )
              )
              -- Building-level fallback for imported legacy units.
              or exists (
                select 1
                from public.facility_buildings building
                where building.legacy_site_id = target.id
                  and public.location_access_allows(
                    target.organization_id,
                    target.zone_id,
                    building.site_id,
                    building.id,
                    null,
                    null,
                    p_requirement
                  )
              )
            )
          )
        )
    )
$$;

revoke all on function public.canonical_or_legacy_site_access_allows(uuid, text)
  from public, anon;
grant execute on function public.canonical_or_legacy_site_access_allows(uuid, text)
  to authenticated;

create or replace function public.has_site_access(p_site_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select public.canonical_or_legacy_site_access_allows(p_site_id, 'read')
$$;

create or replace function public.can_write_site(p_site_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select public.canonical_or_legacy_site_access_allows(p_site_id, 'write')
$$;

create or replace function public.can_manage_site(p_site_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select public.canonical_or_legacy_site_access_allows(p_site_id, 'manage')
$$;

revoke all on function public.has_site_access(uuid) from public, anon;
revoke all on function public.can_write_site(uuid) from public, anon;
revoke all on function public.can_manage_site(uuid) from public, anon;

grant execute on function public.has_site_access(uuid) to authenticated;
grant execute on function public.can_write_site(uuid) to authenticated;
grant execute on function public.can_manage_site(uuid) to authenticated;

-- Record who approved an email-specific invitation after Auth creates the user.
create or replace function public.mark_invited_profile_approval(
  p_user_id uuid,
  p_invitation_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_creator uuid;
begin
  select created_by into v_creator
  from public.organization_invitations
  where id = p_invitation_id
    and accepted_by = p_user_id;

  if found then
    update public.profiles
    set approved_at = coalesce(approved_at, now()),
        approved_by = coalesce(approved_by, v_creator),
        approval_note = coalesce(
          approval_note,
          'Accepted organization invitation'
        ),
        updated_at = now()
    where id = p_user_id
      and approval_status = 'approved';
  end if;
end;
$$;

revoke all on function public.mark_invited_profile_approval(uuid, uuid)
  from public, anon, authenticated;

create or replace function public.finalize_invited_profile_approval()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
begin
  if new.accepted_by is not null
     and new.accepted_at is not null
     and (
       old.accepted_by is distinct from new.accepted_by
       or old.accepted_at is distinct from new.accepted_at
     ) then
    perform public.mark_invited_profile_approval(new.accepted_by, new.id);
  end if;
  return new;
end;
$$;

drop trigger if exists organization_invitation_finalize_profile
  on public.organization_invitations;
create trigger organization_invitation_finalize_profile
  after update of accepted_at, accepted_by
  on public.organization_invitations
  for each row execute function public.finalize_invited_profile_approval();

comment on function public.canonical_or_legacy_site_access_allows(uuid, text) is
  'Compatibility authorization bridge so hierarchy-scoped v1.5 grants work with legacy site-oriented application paths.';
