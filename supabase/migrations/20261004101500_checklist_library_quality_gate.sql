-- Seven-language quality gate for the professional checklist library.
-- A library template may be published only when every active item has a
-- complete, non-empty translation in all seven supported field languages and
-- the checklist has enough distinct, reviewable inspection content.

create or replace function public.checklist_library_content_is_publishable(
  p_template_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  with stats as (
    select
      count(*) filter (where i.is_active) as active_count,
      count(*) filter (
        where i.is_active
          and nullif(trim(i.description_en), '') is not null
          and nullif(trim(i.description_ar), '') is not null
          and nullif(trim(i.description_bn), '') is not null
          and nullif(trim(i.description_hi), '') is not null
          and nullif(trim(i.description_ml), '') is not null
          and nullif(trim(i.description_tl), '') is not null
          and nullif(trim(i.description_ta), '') is not null
      ) as translated_count,
      count(distinct lower(regexp_replace(trim(i.description_en), '\\s+', ' ', 'g')))
        filter (where i.is_active) as distinct_english_count
    from public.checklist_library_template_items i
    where i.library_template_id = p_template_id
  )
  select
    active_count >= 12
    and translated_count = active_count
    and distinct_english_count = active_count
  from stats;
$$;
create or replace function public.guard_checklist_library_publication()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  required_languages constant text[] := array['en','ar','bn','hi','ml','tl','ta'];
begin
  if new.is_published then
    if cardinality(new.languages) <> 7
       or not (new.languages @> required_languages)
       or not (required_languages @> new.languages) then
      raise exception 'published library templates must declare exactly the seven supported languages';
    end if;

    if not public.checklist_library_content_is_publishable(new.id) then
      raise exception 'library template % cannot be published: at least 12 distinct active items with complete seven-language translations are required', new.slug;
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists checklist_library_publish_quality_gate
  on public.checklist_library_templates;
create trigger checklist_library_publish_quality_gate
  before insert or update of is_published, languages
  on public.checklist_library_templates
  for each row execute function public.guard_checklist_library_publication();
create or replace function public.guard_published_library_item_quality()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_published boolean;
begin
  select t.is_published into v_published
  from public.checklist_library_templates t
  where t.id = new.library_template_id;

  if coalesce(v_published, false) and new.is_active then
    if nullif(trim(new.description_en), '') is null
       or nullif(trim(new.description_ar), '') is null
       or nullif(trim(new.description_bn), '') is null
       or nullif(trim(new.description_hi), '') is null
       or nullif(trim(new.description_ml), '') is null
       or nullif(trim(new.description_tl), '') is null
       or nullif(trim(new.description_ta), '') is null then
      raise exception 'active items in a published library template require all seven translations';
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists checklist_library_item_translation_gate
  on public.checklist_library_template_items;
create trigger checklist_library_item_translation_gate
  before insert or update of is_active, description_en, description_ar,
    description_bn, description_hi, description_ml, description_tl, description_ta
  on public.checklist_library_template_items
  for each row execute function public.guard_published_library_item_quality();
revoke all on function public.checklist_library_content_is_publishable(uuid) from public, anon;
revoke all on function public.guard_checklist_library_publication() from public;
revoke all on function public.guard_published_library_item_quality() from public;
grant execute on function public.checklist_library_content_is_publishable(uuid) to authenticated;
