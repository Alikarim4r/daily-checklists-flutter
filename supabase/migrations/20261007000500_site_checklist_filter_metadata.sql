-- CheckAdmin legacy-structure metadata requested for filtering in Viewer.
alter table public.sites
  add column if not exists checklist_category text not null default 'general',
  add column if not exists floor_scope text not null default 'all';

alter table public.sites
  drop constraint if exists sites_checklist_category_allowed;
alter table public.sites
  add constraint sites_checklist_category_allowed
  check (checklist_category in (
    'general',
    'hygiene',
    'irrigation',
    'safety',
    'food',
    'stores',
    'maintenance'
  ));

alter table public.sites
  drop constraint if exists sites_floor_scope_format;
alter table public.sites
  add constraint sites_floor_scope_format
  check (
    floor_scope in (
      'all',
      'basement',
      'parking',
      'ground',
      'first',
      'roof'
    )
    or floor_scope ~ '^floor_number:-?[0-9]{1,3}$'
  );

create index if not exists sites_checklist_category_idx
  on public.sites (checklist_category);
create index if not exists sites_floor_scope_idx
  on public.sites (floor_scope);

comment on column public.sites.checklist_category is
  'Checklist classification metadata for filtering; not rendered inside checklist items.';
comment on column public.sites.floor_scope is
  'Floor targeting metadata for filtering: all/basement/parking/ground/first/roof or floor_number:N.';
