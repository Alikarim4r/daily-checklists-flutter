-- v1.5.0: company join codes and scoped employee invitations.
-- Removes the need for platform-owner involvement in normal customer onboarding.

alter table public.organizations
  add column if not exists join_code text;

alter table public.organizations
  alter column join_code
  set default ('ORG-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10)));

update public.organizations
set join_code = 'ORG-' || upper(substr(replace(id::text, '-', ''), 1, 10))
where join_code is null or trim(join_code) = '';

create unique index if not exists organizations_join_code_uidx
  on public.organizations (upper(join_code))
  where join_code is not null;

alter table public.organizations
  drop constraint if exists organizations_join_code_format;
alter table public.organizations
  add constraint organizations_join_code_format
  check (join_code is null or join_code ~ '^[A-Z0-9-]{6,24}$');

create table if not exists public.organization_invitations (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null
    references public.organizations(id) on delete cascade,
  email text not null,
  full_name text,
  role public.user_role not null default 'viewer',
  invite_code text not null,
  created_by uuid references public.profiles(id) on delete set null,
  expires_at timestamptz not null default (now() + interval '7 days'),
  accepted_at timestamptz,
  accepted_by uuid references public.profiles(id) on delete set null,
  canceled_at timestamptz,
  created_at timestamptz not null default now(),
  constraint organization_invitations_email_nonempty
    check (position('@' in email) > 1),
  constraint organization_invitations_role_allowed
    check (role in ('super_admin','site_admin','technician','viewer')),
  constraint organization_invitations_code_format
    check (invite_code ~ '^INV-[A-Z0-9]{8,16}$')
);

create unique index if not exists organization_invitations_code_uidx
  on public.organization_invitations (upper(invite_code));

create index if not exists organization_invitations_org_email_idx
  on public.organization_invitations (organization_id, lower(email), created_at desc);

create table if not exists public.organization_invitation_scopes (
  id uuid primary key default gen_random_uuid(),
  invitation_id uuid not null
    references public.organization_invitations(id) on delete cascade,
  organization_id uuid references public.organizations(id) on delete cascade,
  site_id uuid references public.sites(id) on delete cascade,
  building_id uuid references public.facility_buildings(id) on delete cascade,
  floor_id uuid references public.facility_floors(id) on delete cascade,
  area_id uuid references public.facility_areas(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint organization_invitation_scopes_exactly_one check (
    num_nonnulls(
      organization_id, site_id, building_id, floor_id, area_id
    ) = 1
  )
);

create index if not exists organization_invitation_scopes_invite_idx
  on public.organization_invitation_scopes (invitation_id);

alter table public.organization_invitations enable row level security;
alter table public.organization_invitation_scopes enable row level security;

revoke all on public.organization_invitations from anon;
revoke all on public.organization_invitation_scopes from anon;
grant select, insert, update, delete on public.organization_invitations
  to authenticated;
grant select, insert, update, delete on public.organization_invitation_scopes
  to authenticated;

drop policy if exists organization_invitations_manage
  on public.organization_invitations;
create policy organization_invitations_manage
  on public.organization_invitations
  for all to authenticated
  using (
    public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  )
  with check (
    public.is_platform_owner()
    or public.is_org_super_admin(organization_id)
  );

drop policy if exists organization_invitation_scopes_manage
  on public.organization_invitation_scopes;
create policy organization_invitation_scopes_manage
  on public.organization_invitation_scopes
  for all to authenticated
  using (
    exists (
      select 1
      from public.organization_invitations invitation
      where invitation.id = organization_invitation_scopes.invitation_id
        and (
          public.is_platform_owner()
          or public.is_org_super_admin(invitation.organization_id)
        )
    )
  )
  with check (
    exists (
      select 1
      from public.organization_invitations invitation
      where invitation.id = organization_invitation_scopes.invitation_id
        and (
          public.is_platform_owner()
          or public.is_org_super_admin(invitation.organization_id)
        )
    )
  );

create or replace function public.create_organization_invitation(
  p_email text,
  p_full_name text default null,
  p_role public.user_role default 'viewer',
  p_scopes jsonb default '[]'::jsonb,
  p_organization_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_actor uuid := auth.uid();
  v_actor_profile public.profiles%rowtype;
  v_org uuid;
  v_invite uuid;
  v_code text;
  v_scope jsonb;
  v_scope_type text;
  v_scope_id uuid;
  v_scope_org uuid;
  v_email text := lower(trim(coalesce(p_email, '')));
begin
  if v_actor is null then
    raise exception 'Not authenticated';
  end if;

  select * into v_actor_profile
  from public.profiles
  where id = v_actor
    and is_active
    and approval_status = 'approved';

  if not found then
    raise exception 'Active profile required';
  end if;

  if public.is_platform_owner() then
    v_org := coalesce(p_organization_id, v_actor_profile.home_organization_id);
  else
    v_org := v_actor_profile.home_organization_id;
    if p_organization_id is not null and p_organization_id <> v_org then
      raise exception 'Cannot invite users to another organization';
    end if;
    if not public.is_org_super_admin(v_org) then
      raise exception 'Only the organization owner can invite users';
    end if;
  end if;

  if v_org is null then
    raise exception 'Organization is required';
  end if;

  if position('@' in v_email) <= 1 then
    raise exception 'Valid email is required';
  end if;

  if p_role not in ('super_admin','site_admin','technician','viewer') then
    raise exception 'Unsupported invitation role';
  end if;

  if p_role = 'super_admin'
     and not (public.is_platform_owner() or v_actor_profile.role = 'super_admin') then
    raise exception 'Only a super admin can invite another super admin';
  end if;

  -- Replace any outstanding invitation for this address in this organization.
  update public.organization_invitations
  set canceled_at = now()
  where organization_id = v_org
    and lower(email) = v_email
    and accepted_at is null
    and canceled_at is null;

  v_code := 'INV-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));

  insert into public.organization_invitations (
    organization_id, email, full_name, role, invite_code, created_by
  )
  values (
    v_org,
    v_email,
    nullif(trim(coalesce(p_full_name, '')), ''),
    p_role,
    v_code,
    v_actor
  )
  returning id into v_invite;

  if jsonb_typeof(p_scopes) <> 'array' then
    raise exception 'Invitation scopes must be an array';
  end if;

  for v_scope in select value from jsonb_array_elements(p_scopes)
  loop
    v_scope_type := lower(trim(coalesce(v_scope->>'type', '')));
    begin
      v_scope_id := (v_scope->>'id')::uuid;
    exception when others then
      raise exception 'Invalid scope id';
    end;

    if v_scope_type = 'organization' then
      if v_scope_id <> v_org then
        raise exception 'Organization scope mismatch';
      end if;
      insert into public.organization_invitation_scopes(
        invitation_id, organization_id
      ) values (v_invite, v_org);

    elsif v_scope_type = 'site' then
      select organization_id into v_scope_org
      from public.sites where id = v_scope_id;
      if v_scope_org is distinct from v_org then
        raise exception 'Site is outside the invitation organization';
      end if;
      insert into public.organization_invitation_scopes(
        invitation_id, site_id
      ) values (v_invite, v_scope_id);

    elsif v_scope_type = 'building' then
      select public.location_scope_organization_id(
        null, null, null, v_scope_id, null, null
      ) into v_scope_org;
      if v_scope_org is distinct from v_org then
        raise exception 'Building is outside the invitation organization';
      end if;
      insert into public.organization_invitation_scopes(
        invitation_id, building_id
      ) values (v_invite, v_scope_id);

    elsif v_scope_type = 'floor' then
      select public.location_scope_organization_id(
        null, null, null, null, v_scope_id, null
      ) into v_scope_org;
      if v_scope_org is distinct from v_org then
        raise exception 'Floor is outside the invitation organization';
      end if;
      insert into public.organization_invitation_scopes(
        invitation_id, floor_id
      ) values (v_invite, v_scope_id);

    elsif v_scope_type = 'area' then
      select public.location_scope_organization_id(
        null, null, null, null, null, v_scope_id
      ) into v_scope_org;
      if v_scope_org is distinct from v_org then
        raise exception 'Area is outside the invitation organization';
      end if;
      insert into public.organization_invitation_scopes(
        invitation_id, area_id
      ) values (v_invite, v_scope_id);

    else
      raise exception 'Unsupported invitation scope type';
    end if;
  end loop;

  -- A missing explicit scope means organization-wide access.
  if not exists (
    select 1 from public.organization_invitation_scopes
    where invitation_id = v_invite
  ) then
    insert into public.organization_invitation_scopes(
      invitation_id, organization_id
    ) values (v_invite, v_org);
  end if;

  return jsonb_build_object(
    'id', v_invite,
    'organization_id', v_org,
    'email', v_email,
    'role', p_role::text,
    'invite_code', v_code,
    'expires_at', now() + interval '7 days'
  );
end;
$$;

revoke all on function public.create_organization_invitation(
  text,text,public.user_role,jsonb,uuid
) from public, anon;
grant execute on function public.create_organization_invitation(
  text,text,public.user_role,jsonb,uuid
) to authenticated;

create or replace function public.cancel_organization_invitation(
  p_invitation_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_org uuid;
begin
  select organization_id into v_org
  from public.organization_invitations
  where id = p_invitation_id;

  if v_org is null then
    raise exception 'Invitation not found';
  end if;

  if not (
    public.is_platform_owner()
    or public.is_org_super_admin(v_org)
  ) then
    raise exception 'Not allowed';
  end if;

  update public.organization_invitations
  set canceled_at = now()
  where id = p_invitation_id
    and accepted_at is null;
end;
$$;

revoke all on function public.cancel_organization_invitation(uuid)
  from public, anon;
grant execute on function public.cancel_organization_invitation(uuid)
  to authenticated;

-- Registration now recognizes either an email-specific invitation code or a
-- general company join code. The company-owner path remains unchanged.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_company_signup boolean :=
    coalesce(new.raw_user_meta_data->>'requested_role', '') = 'company_owner_request';
  v_requested_role text :=
    lower(trim(coalesce(new.raw_user_meta_data->>'requested_role', 'technician_request')));
  v_access_code text :=
    upper(trim(coalesce(new.raw_user_meta_data->>'access_code', '')));
  v_invite public.organization_invitations%rowtype;
  v_join_org uuid;
  v_role public.user_role := 'viewer';
  v_status public.approval_status := 'pending';
  v_active boolean := false;
  v_home_org uuid;
  v_self_signup boolean := false;
begin
  if v_company_signup then
    v_self_signup := true;
    v_role := 'viewer';
  elsif v_access_code <> '' then
    select * into v_invite
    from public.organization_invitations
    where upper(invite_code) = v_access_code
      and lower(email) = lower(new.email)
      and accepted_at is null
      and canceled_at is null
      and expires_at > now()
    order by created_at desc
    limit 1;

    if found then
      v_role := v_invite.role;
      v_status := 'approved';
      v_active := true;
      v_home_org := v_invite.organization_id;
    else
      select id into v_join_org
      from public.organizations
      where upper(join_code) = v_access_code
        and is_active
      limit 1;

      if v_join_org is not null then
        v_home_org := v_join_org;
        v_role := case
          when v_requested_role = 'viewer' then 'viewer'::public.user_role
          else 'technician_request'::public.user_role
        end;
      else
        raise exception 'Invalid or expired company/invitation code';
      end if;
    end if;
  end if;

  insert into public.profiles (
    id, full_name, email, role, is_active, approval_status,
    home_organization_id, self_service_company_signup
  )
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
    new.email,
    v_role,
    v_active,
    v_status,
    v_home_org,
    v_self_signup
  )
  on conflict (id) do update set
    full_name = excluded.full_name,
    email = excluded.email,
    role = case
      when excluded.approval_status = 'approved' then excluded.role
      else public.profiles.role
    end,
    is_active = public.profiles.is_active or excluded.is_active,
    approval_status = case
      when excluded.approval_status = 'approved' then excluded.approval_status
      else public.profiles.approval_status
    end,
    home_organization_id = coalesce(
      public.profiles.home_organization_id,
      excluded.home_organization_id
    ),
    self_service_company_signup =
      public.profiles.self_service_company_signup
      or excluded.self_service_company_signup,
    updated_at = now();

  if v_invite.id is not null then
    insert into public.user_location_access (
      user_id, role,
      organization_id, site_id, building_id, floor_id, area_id,
      can_read, can_write, can_manage
    )
    select
      new.id,
      v_invite.role,
      scope.organization_id,
      scope.site_id,
      scope.building_id,
      scope.floor_id,
      scope.area_id,
      true,
      v_invite.role in ('super_admin','site_admin','technician'),
      v_invite.role in ('super_admin','site_admin')
    from public.organization_invitation_scopes scope
    where scope.invitation_id = v_invite.id
    on conflict do nothing;

    update public.organization_invitations
    set accepted_at = now(),
        accepted_by = new.id
    where id = v_invite.id;
  end if;

  return new;
end;
$$;

revoke all on function public.handle_new_user()
  from public, anon, authenticated;

comment on column public.organizations.join_code is
  'Organization-scoped code for employee self-registration requests.';
comment on table public.organization_invitations is
  'Email-specific employee invitations created by organization owners.';
comment on table public.organization_invitation_scopes is
  'Hierarchy scopes copied to user_location_access when an invitation is accepted.';
