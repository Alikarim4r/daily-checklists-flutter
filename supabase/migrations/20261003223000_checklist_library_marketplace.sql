-- Online checklist library / marketplace.
-- Library originals are immutable catalog content. Installing a template creates
-- an organization-owned editable draft in checklist_templates.

create table if not exists public.checklist_library_categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name_en text not null,
  name_ar text not null,
  description_en text,
  description_ar text,
  icon_key text not null default 'category',
  sort_order int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint checklist_library_categories_slug_chk
    check (slug ~ '^[a-z0-9][a-z0-9_-]*$')
);
create table if not exists public.checklist_library_templates (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.checklist_library_categories(id) on delete restrict,
  slug text not null unique,
  version_number int not null default 1 check (version_number > 0),
  name_en text not null,
  name_ar text not null,
  description_en text,
  description_ar text,
  facility_tags text[] not null default '{}',
  languages text[] not null default array['en','ar'],
  access_model text not null default 'starter_included'
    check (access_model in ('starter_included','premium')),
  minimum_plan_tier text not null default 'starter'
    check (minimum_plan_tier in ('starter','professional','business')),
  google_play_product_id text unique,
  list_price_minor int check (list_price_minor is null or list_price_minor >= 0),
  list_price_currency text not null default 'QAR'
    check (list_price_currency ~ '^[A-Z]{3}$'),
  form_theme text not null default 'inherit',
  form_theme_accent text,
  is_published boolean not null default false,
  published_at timestamptz,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint checklist_library_templates_slug_chk
    check (slug ~ '^[a-z0-9][a-z0-9_-]*$'),
  constraint checklist_library_paid_product_chk check (
    access_model <> 'premium'
    or (google_play_product_id is not null and length(trim(google_play_product_id)) > 0)
  )
);
create table if not exists public.checklist_library_template_items (
  id uuid primary key default gen_random_uuid(),
  library_template_id uuid not null references public.checklist_library_templates(id) on delete cascade,
  item_index int not null,
  default_answer text not null default 'Y' check (default_answer in ('Y','N','NA')),
  description_en text not null,
  description_ar text,
  description_bn text,
  description_hi text,
  description_ml text,
  description_tl text,
  description_ta text,
  sort_order int not null default 0,
  overdue_after_days int not null default 3 check (overdue_after_days >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint checklist_library_items_unique unique (library_template_id, item_index)
);
create table if not exists public.organization_library_purchases (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  library_template_id uuid not null references public.checklist_library_templates(id) on delete restrict,
  google_play_product_id text not null,
  purchase_token_hash text not null unique,
  order_id text,
  purchase_state text not null default 'purchased'
    check (purchase_state in ('purchased','pending','cancelled','refunded','revoked')),
  purchased_by uuid references public.profiles(id) on delete set null,
  purchased_at timestamptz,
  verified_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (organization_id, library_template_id)
);
create table if not exists public.organization_library_installs (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  library_template_id uuid not null references public.checklist_library_templates(id) on delete restrict,
  library_version int not null,
  installed_template_id uuid not null references public.checklist_templates(id) on delete cascade,
  installed_by uuid references public.profiles(id) on delete set null,
  installed_at timestamptz not null default now(),
  unique (organization_id, library_template_id, library_version)
);
alter table public.checklist_templates
  add column if not exists organization_id uuid references public.organizations(id) on delete cascade,
  add column if not exists library_template_id uuid references public.checklist_library_templates(id) on delete set null,
  add column if not exists library_source_version int;
create index if not exists checklist_templates_organization_idx
  on public.checklist_templates(organization_id)
  where organization_id is not null;
create index if not exists checklist_templates_library_source_idx
  on public.checklist_templates(library_template_id)
  where library_template_id is not null;
create index if not exists checklist_library_templates_category_idx
  on public.checklist_library_templates(category_id, sort_order, name_en);
create index if not exists checklist_library_items_template_idx
  on public.checklist_library_template_items(library_template_id, sort_order, item_index);
create index if not exists organization_library_installs_org_idx
  on public.organization_library_installs(organization_id, installed_at desc);
-- Reuse the project-wide timestamp trigger.
drop trigger if exists checklist_library_categories_set_updated_at on public.checklist_library_categories;
create trigger checklist_library_categories_set_updated_at
  before update on public.checklist_library_categories
  for each row execute function public.set_updated_at();
drop trigger if exists checklist_library_templates_set_updated_at on public.checklist_library_templates;
create trigger checklist_library_templates_set_updated_at
  before update on public.checklist_library_templates
  for each row execute function public.set_updated_at();
drop trigger if exists checklist_library_items_set_updated_at on public.checklist_library_template_items;
create trigger checklist_library_items_set_updated_at
  before update on public.checklist_library_template_items
  for each row execute function public.set_updated_at();
drop trigger if exists organization_library_purchases_set_updated_at on public.organization_library_purchases;
create trigger organization_library_purchases_set_updated_at
  before update on public.organization_library_purchases
  for each row execute function public.set_updated_at();
create or replace function public.library_plan_rank(p_tier text)
returns int language sql immutable parallel safe as $$
  select case lower(coalesce(p_tier,''))
    when 'starter' then 1 when 'professional' then 2 when 'business' then 3 else 0 end;
$$;
create or replace function public.organization_active_plan_tier(p_organization_id uuid)
returns text
language sql stable security definer set search_path = public
as $$
  select s.plan_tier
  from public.organization_subscriptions s
  where s.organization_id = p_organization_id
    and s.subscription_state in ('active','grace_period')
    and (s.expires_at is null or s.expires_at > now())
  limit 1;
$$;
create or replace function public.can_access_library_template(
  p_library_template_id uuid,
  p_organization_id uuid
)
returns boolean
language plpgsql stable security definer set search_path = public
as $$
declare
  v_template public.checklist_library_templates%rowtype;
  v_plan text;
begin
  if auth.uid() is null then return false; end if;
  if public.is_platform_owner() then return true; end if;
  if not public.can_access_organization(p_organization_id) then return false; end if;

  select * into v_template
  from public.checklist_library_templates
  where id = p_library_template_id and is_published = true;
  if not found then return false; end if;

  if v_template.access_model = 'premium' then
    return exists (
      select 1 from public.organization_library_purchases p
      where p.organization_id = p_organization_id
        and p.library_template_id = p_library_template_id
        and p.purchase_state = 'purchased'
    );
  end if;

  v_plan := public.organization_active_plan_tier(p_organization_id);
  return public.library_plan_rank(v_plan) >= public.library_plan_rank(v_template.minimum_plan_tier);
end;
$$;
create or replace function public.list_checklist_library(p_organization_id uuid)
returns table (
  id uuid,
  category_id uuid,
  category_slug text,
  category_name_en text,
  category_name_ar text,
  slug text,
  version_number int,
  name_en text,
  name_ar text,
  description_en text,
  description_ar text,
  facility_tags text[],
  languages text[],
  access_model text,
  minimum_plan_tier text,
  google_play_product_id text,
  list_price_minor int,
  list_price_currency text,
  form_theme text,
  form_theme_accent text,
  item_count bigint,
  can_access boolean,
  installed_template_id uuid,
  installed_library_version int
)
language sql stable security definer set search_path = public
as $$
  select t.id, t.category_id, c.slug, c.name_en, c.name_ar,
         t.slug, t.version_number, t.name_en, t.name_ar,
         t.description_en, t.description_ar, t.facility_tags, t.languages,
         t.access_model, t.minimum_plan_tier, t.google_play_product_id,
         t.list_price_minor, t.list_price_currency,
         t.form_theme, t.form_theme_accent,
         (select count(*) from public.checklist_library_template_items i
          where i.library_template_id = t.id and i.is_active = true) as item_count,
         public.can_access_library_template(t.id, p_organization_id) as can_access,
         li.installed_template_id,
         li.library_version
  from public.checklist_library_templates t
  join public.checklist_library_categories c on c.id = t.category_id and c.is_active = true
  left join lateral (
    select oi.installed_template_id, oi.library_version
    from public.organization_library_installs oi
    where oi.organization_id = p_organization_id
      and oi.library_template_id = t.id
    order by oi.library_version desc, oi.installed_at desc
    limit 1
  ) li on true
  where t.is_published = true
    and (public.is_platform_owner() or public.can_access_organization(p_organization_id))
  order by c.sort_order, t.sort_order, t.name_en;
$$;
create or replace function public.install_checklist_library_template(
  p_library_template_id uuid,
  p_organization_id uuid
)
returns uuid
language plpgsql security definer set search_path = public
as $$
declare
  v_source public.checklist_library_templates%rowtype;
  v_existing uuid;
  v_template_id uuid;
  v_family text;
  v_code text;
  v_org_suffix text;
begin
  if not (
    public.is_platform_owner()
    or public.is_org_super_admin(p_organization_id)
  ) then
    raise exception 'not authorized to install organization templates';
  end if;

  if not public.can_access_library_template(p_library_template_id, p_organization_id) then
    raise exception 'library template entitlement required';
  end if;

  select * into strict v_source
  from public.checklist_library_templates
  where id = p_library_template_id and is_published = true;

  select installed_template_id into v_existing
  from public.organization_library_installs
  where organization_id = p_organization_id
    and library_template_id = p_library_template_id
    and library_version = v_source.version_number
  limit 1;
  if v_existing is not null then return v_existing; end if;

  v_org_suffix := upper(substr(replace(p_organization_id::text, '-', ''), 1, 8));
  v_family := upper(regexp_replace('LIB_' || v_source.slug || '_' || v_org_suffix, '[^A-Za-z0-9_]', '_', 'g'));
  v_code := v_family || '_L' || v_source.version_number::text;

  insert into public.checklist_templates (
    code, name_en, name_ar, is_active, form_theme, form_theme_accent,
    family_code, version_number, lifecycle_status, organization_id,
    library_template_id, library_source_version
  ) values (
    v_code, v_source.name_en, v_source.name_ar, true,
    v_source.form_theme, v_source.form_theme_accent,
    v_family, v_source.version_number, 'draft', p_organization_id,
    v_source.id, v_source.version_number
  ) returning id into v_template_id;

  insert into public.checklist_template_items (
    template_id, item_index, default_answer,
    description_en, description_ar, description_bn, description_hi,
    description_ml, description_tl, description_ta,
    sort_order, is_active, overdue_after_days
  )
  select v_template_id, i.item_index, i.default_answer,
         i.description_en, i.description_ar, i.description_bn, i.description_hi,
         i.description_ml, i.description_tl, i.description_ta,
         i.sort_order, i.is_active, i.overdue_after_days
  from public.checklist_library_template_items i
  where i.library_template_id = v_source.id
  order by i.sort_order, i.item_index;

  insert into public.organization_library_installs (
    organization_id, library_template_id, library_version,
    installed_template_id, installed_by
  ) values (
    p_organization_id, v_source.id, v_source.version_number,
    v_template_id, auth.uid()
  );

  return v_template_id;
end;
$$;
-- Library catalog is browseable by approved users, but paid item bodies are
-- readable only after entitlement. Platform owner can curate everything.
alter table public.checklist_library_categories enable row level security;
alter table public.checklist_library_templates enable row level security;
alter table public.checklist_library_template_items enable row level security;
alter table public.organization_library_purchases enable row level security;
alter table public.organization_library_installs enable row level security;
drop policy if exists library_categories_read on public.checklist_library_categories;
create policy library_categories_read on public.checklist_library_categories
  for select to authenticated using (public.is_approved_active_user() or public.is_platform_owner());
drop policy if exists library_categories_owner_write on public.checklist_library_categories;
create policy library_categories_owner_write on public.checklist_library_categories
  for all to authenticated using (public.is_platform_owner()) with check (public.is_platform_owner());
drop policy if exists library_templates_read on public.checklist_library_templates;
create policy library_templates_read on public.checklist_library_templates
  for select to authenticated using (public.is_approved_active_user() or public.is_platform_owner());
drop policy if exists library_templates_owner_write on public.checklist_library_templates;
create policy library_templates_owner_write on public.checklist_library_templates
  for all to authenticated using (public.is_platform_owner()) with check (public.is_platform_owner());
drop policy if exists library_items_read on public.checklist_library_template_items;
create policy library_items_read on public.checklist_library_template_items
  for select to authenticated using (
    public.is_platform_owner()
    or exists (
      select 1
      from public.checklist_library_templates t
      join public.profiles p on p.id = auth.uid()
      where t.id = checklist_library_template_items.library_template_id
        and p.home_organization_id is not null
        and public.can_access_library_template(t.id, p.home_organization_id)
    )
  );
drop policy if exists library_items_owner_write on public.checklist_library_template_items;
create policy library_items_owner_write on public.checklist_library_template_items
  for all to authenticated using (public.is_platform_owner()) with check (public.is_platform_owner());
drop policy if exists organization_library_purchases_read on public.organization_library_purchases;
create policy organization_library_purchases_read on public.organization_library_purchases
  for select to authenticated using (
    public.is_platform_owner() or public.is_org_super_admin(organization_id)
  );
revoke insert, update, delete on public.organization_library_purchases from authenticated;
drop policy if exists organization_library_installs_read on public.organization_library_installs;
create policy organization_library_installs_read on public.organization_library_installs
  for select to authenticated using (
    public.is_platform_owner() or public.can_access_organization(organization_id)
  );
revoke insert, update, delete on public.organization_library_installs from authenticated;
-- Global templates remain owner-managed. Organization-owned imported templates
-- are editable by that organization's super admin.
drop policy if exists checklist_templates_select on public.checklist_templates;
create policy checklist_templates_select on public.checklist_templates
  for select to authenticated using (
    (organization_id is null and (public.is_approved_active_user() or public.is_platform_owner()))
    or (organization_id is not null and public.can_access_organization(organization_id))
    or public.is_platform_owner()
  );
drop policy if exists checklist_templates_write on public.checklist_templates;
create policy checklist_templates_write on public.checklist_templates
  for all to authenticated
  using (
    (organization_id is null and public.is_platform_owner())
    or (organization_id is not null and (public.is_platform_owner() or public.is_org_super_admin(organization_id)))
  )
  with check (
    (organization_id is null and public.is_platform_owner())
    or (organization_id is not null and (public.is_platform_owner() or public.is_org_super_admin(organization_id)))
  );
drop policy if exists checklist_template_items_select on public.checklist_template_items;
create policy checklist_template_items_select on public.checklist_template_items
  for select to authenticated using (
    exists (
      select 1 from public.checklist_templates t
      where t.id = checklist_template_items.template_id
        and (
          (t.organization_id is null and (public.is_approved_active_user() or public.is_platform_owner()))
          or (t.organization_id is not null and public.can_access_organization(t.organization_id))
          or public.is_platform_owner()
        )
    )
  );
drop policy if exists checklist_template_items_write on public.checklist_template_items;
create policy checklist_template_items_write on public.checklist_template_items
  for all to authenticated
  using (
    exists (
      select 1 from public.checklist_templates t
      where t.id = checklist_template_items.template_id
        and (
          (t.organization_id is null and public.is_platform_owner())
          or (t.organization_id is not null and (public.is_platform_owner() or public.is_org_super_admin(t.organization_id)))
        )
    )
  )
  with check (
    exists (
      select 1 from public.checklist_templates t
      where t.id = checklist_template_items.template_id
        and (
          (t.organization_id is null and public.is_platform_owner())
          or (t.organization_id is not null and (public.is_platform_owner() or public.is_org_super_admin(t.organization_id)))
        )
    )
  );
revoke all on function public.library_plan_rank(text) from public;
revoke all on function public.organization_active_plan_tier(uuid) from public;
revoke all on function public.can_access_library_template(uuid,uuid) from public;
revoke all on function public.list_checklist_library(uuid) from public, anon;
revoke all on function public.install_checklist_library_template(uuid,uuid) from public, anon;
grant execute on function public.list_checklist_library(uuid) to authenticated;
grant execute on function public.install_checklist_library_template(uuid,uuid) to authenticated;
