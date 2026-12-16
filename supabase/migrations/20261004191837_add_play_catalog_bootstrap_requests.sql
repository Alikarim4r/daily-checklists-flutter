create table if not exists public.play_catalog_bootstrap_requests (
  id uuid primary key,
  action text not null check (action in ('probe','bootstrap')),
  payload jsonb not null default '{}'::jsonb,
  expires_at timestamptz not null,
  used_at timestamptz,
  result jsonb,
  created_at timestamptz not null default now()
);
alter table public.play_catalog_bootstrap_requests enable row level security;
comment on table public.play_catalog_bootstrap_requests is 'One-time audited requests for controlled Google Play catalog administration; no client RLS policies.';;
