#!/usr/bin/env python3
import hashlib, json, pathlib, re, sys
ROOT=pathlib.Path(__file__).resolve().parents[2]
SCRATCH=ROOT/'.scratch/library_v2'
OUT=ROOT/'supabase/migrations/20261004103000_expand_checklist_library_v2.sql'
LANGS=['en','ar','bn','hi','ml','tl','ta']
COLS=[f'description_{x}' for x in LANGS]
REQUIRED_SCRIPTS={
 'ar': re.compile(r'[\u0600-\u06ff]'),
 'bn': re.compile(r'[\u0980-\u09ff]'),
 'hi': re.compile(r'[\u0900-\u097f]'),
 'ml': re.compile(r'[\u0d00-\u0d7f]'),
 'ta': re.compile(r'[\u0b80-\u0bff]'),
}
EXISTING={
 'school_daily_facilities','washroom_hygiene_safety','pantry_kitchenette','office_area','prayer_hall',
 'swimming_pool','theatre_auditorium','mechanical_plant_room','electrical_room','warehouse_storage',
 'gym_fitness','clinic_first_aid','server_data_room','playground_outdoor'
}
EXISTING_PRODUCTS={
 'swimming_pool':('checklib_swimming_pool',3900),
 'theatre_auditorium':('checklib_theatre_auditorium',3900),
 'mechanical_plant_room':('checklib_mechanical_plant',4900),
 'electrical_room':('checklib_electrical_room',4900),
 'warehouse_storage':('checklib_warehouse_storage',2900),
 'gym_fitness':('checklib_gym_fitness',2900),
 'clinic_first_aid':('checklib_clinic_first_aid',3900),
 'server_data_room':('checklib_server_data_room',4900),
 'playground_outdoor':('checklib_playground_outdoor',2900),
}
# A useful starter library ships with the subscription; specialized operational
# packs remain individually purchasable.
STARTER={
 'school_daily_facilities','classroom_learning_space','school_library',
 'washroom_hygiene_safety','public_toilet_high_traffic','shower_changing_room','janitor_cleaning_room','ablution_wudu_area',
 'office_area','meeting_conference_room','reception_waiting_area','records_archive_room',
 'prayer_hall','mosque_support_spaces','pantry_kitchenette','restaurant_dining_area',
 'hotel_guest_room','hotel_bathroom','hotel_corridor','residential_common_area','residential_kitchen','residential_bathroom',
 'parking_car_park','external_road_walkway','landscape_irrigation','fire_exit_route','fire_door_inspection',
 'security_guard_room','retail_shop','public_service_counter','waste_room_general','recycling_area'
}
HIGH_COMPLEXITY={'technical','healthcare','laboratory','fire_life_safety','food_beverage'}

def q(s): return "'"+str(s).replace("'","''")+"'"
def arr(xs): return 'array['+','.join(q(x) for x in xs)+']::text[]'
def product_id(slug):
    h=hashlib.sha1(slug.encode()).hexdigest()[:6]
    return ('cl_'+slug[:28]+'_'+h)[:40]
def normalize(s): return re.sub(r'\W+',' ',s.lower(),flags=re.UNICODE).strip()

def validate(spec,catalog):
    errors=[]
    specs={x['slug']:x for x in spec['templates']}
    if len(catalog)!=len(specs): errors.append(f'template count {len(catalog)} != {len(specs)}')
    for t in catalog:
        slug=t.get('slug','')
        if slug not in specs: errors.append(f'unknown slug {slug}'); continue
        if t.get('category_slug')!=specs[slug]['category_slug']: errors.append(f'{slug}: category changed')
        items=t.get('items',[])
        if len(items)<12: errors.append(f'{slug}: only {len(items)} items')
        exact=set()
        for pos,it in enumerate(items,1):
            if it.get('item_index')!=pos: errors.append(f'{slug}: bad item index {it.get("item_index")} expected {pos}')
            if it.get('default_answer') not in {'Y','N','NA'}: errors.append(f'{slug}:{pos}: bad default')
            if not isinstance(it.get('overdue_days'),int) or not 1<=it['overdue_days']<=7: errors.append(f'{slug}:{pos}: bad overdue')
            en=it.get('description_en','').strip(); n=normalize(en)
            if n in exact: errors.append(f'{slug}:{pos}: duplicate English'); exact.add(n)
            if any(x in en.lower() for x in ('todo','placeholder','lorem ipsum','...')): errors.append(f'{slug}:{pos}: placeholder')
            for lang,col in zip(LANGS,COLS):
                text=str(it.get(col,'')).strip()
                if len(text)<8: errors.append(f'{slug}:{pos}: missing {lang}')
                if lang in REQUIRED_SCRIPTS and text and not REQUIRED_SCRIPTS[lang].search(text): errors.append(f'{slug}:{pos}: {lang} script missing')
                if lang!='en' and text==en: errors.append(f'{slug}:{pos}: {lang} identical to English')
        tags=t.get('facility_tags',[])
        if not 4<=len(tags)<=8: errors.append(f'{slug}: facility_tags count {len(tags)}')
    if errors:
        print('\n'.join(errors[:100]),file=sys.stderr); raise SystemExit(f'catalog validation failed ({len(errors)} errors)')

def main():
    spec=json.loads((SCRATCH/'catalog_spec.json').read_text())
    catalog=json.loads((SCRATCH/'catalog_generated.json').read_text())
    validate(spec,catalog)
    cats={c['slug']:c for c in spec['categories']}
    lines=[]
    lines += ['-- Expanded professional seven-language checklist library v2.',
              '-- Generated from structured catalog content; do not hand-edit item rows.',
              '-- Every published checklist is validated by the seven-language quality gate.','']
    lines += ['insert into public.checklist_library_categories (slug,name_en,name_ar,icon_key,sort_order,is_active) values']
    cv=[]
    for n,c in enumerate(cats.values(),1): cv.append(f"  ({q(c['slug'])},{q(c['name_en'])},{q(c['name_ar'])},{q(c['icon_key'])},{n*10},true)")
    lines += [',\n'.join(cv), 'on conflict (slug) do update set name_en=excluded.name_en,name_ar=excluded.name_ar,icon_key=excluded.icon_key,sort_order=excluded.sort_order,is_active=true;','']
    slugs=[t['slug'] for t in catalog]
    lines += [f"update public.checklist_library_templates set is_published=false where slug in ({','.join(q(s) for s in slugs)});",'']
    lines += ['insert into public.checklist_library_templates (category_id,slug,version_number,name_en,name_ar,description_en,description_ar,facility_tags,languages,access_model,minimum_plan_tier,google_play_product_id,list_price_minor,list_price_currency,is_published,published_at,sort_order) values']
    tv=[]
    for n,t in enumerate(catalog,1):
        cat=t['category_slug']; slug=t['slug']; premium=slug not in STARTER
        if slug in EXISTING_PRODUCTS: pid,price=EXISTING_PRODUCTS[slug]
        elif premium:
            pid=product_id(slug); price=3900 if cat in HIGH_COMPLEXITY else 2900
        else: pid=None; price=None
        ver=2 if slug in EXISTING else 1
        cid=f"(select id from public.checklist_library_categories where slug={q(cat)})"
        tv.append('  ('+','.join([
            cid,q(slug),str(ver),q(t['name_en']),q(t['name_ar']),q(t['description_en']),q(t['description_ar']),arr(t['facility_tags']),arr(LANGS),q('premium' if premium else 'starter_included'),q('starter'),('null' if pid is None else q(pid)),('null' if price is None else str(price)),q('QAR'),'false','null',str(n*10)
        ])+')')
    lines += [',\n'.join(tv), '''on conflict (slug) do update set
  category_id=excluded.category_id,
  version_number=excluded.version_number,
  name_en=excluded.name_en,name_ar=excluded.name_ar,
  description_en=excluded.description_en,description_ar=excluded.description_ar,
  facility_tags=excluded.facility_tags,languages=excluded.languages,
  access_model=excluded.access_model,minimum_plan_tier=excluded.minimum_plan_tier,
  google_play_product_id=excluded.google_play_product_id,list_price_minor=excluded.list_price_minor,
  list_price_currency=excluded.list_price_currency,is_published=false,
  sort_order=excluded.sort_order;''','']
    lines += ['insert into public.checklist_library_template_items (library_template_id,item_index,default_answer,description_en,description_ar,description_bn,description_hi,description_ml,description_tl,description_ta,sort_order,overdue_after_days,is_active) values']
    iv=[]
    for t in catalog:
        tid=f"(select id from public.checklist_library_templates where slug={q(t['slug'])})"
        for it in t['items']:
            vals=[tid,str(it['item_index']),q(it['default_answer'])]+[q(it[c]) for c in COLS]+[str(it['item_index']),str(it['overdue_days']),'true']
            iv.append('  ('+','.join(vals)+')')
    lines += [',\n'.join(iv), '''on conflict (library_template_id,item_index) do update set
  default_answer=excluded.default_answer,
  description_en=excluded.description_en,description_ar=excluded.description_ar,
  description_bn=excluded.description_bn,description_hi=excluded.description_hi,
  description_ml=excluded.description_ml,description_tl=excluded.description_tl,
  description_ta=excluded.description_ta,sort_order=excluded.sort_order,
  overdue_after_days=excluded.overdue_after_days,is_active=true;''','']
    # Publish only after all item translations exist, so the quality trigger can verify content.
    lines += [f"update public.checklist_library_templates set languages={arr(LANGS)}, is_published=true, published_at=coalesce(published_at,now()) where slug in ({','.join(q(s) for s in slugs)});",'']
    lines += ["do $$ declare bad record; begin select t.slug into bad from public.checklist_library_templates t where t.slug in ("+','.join(q(s) for s in slugs)+") and not public.checklist_library_content_is_publishable(t.id) limit 1; if bad.slug is not null then raise exception 'library quality validation failed for %', bad.slug; end if; end $$;",'']
    OUT.write_text('\n'.join(lines))
    print(f'WROTE {OUT.relative_to(ROOT)} templates={len(catalog)} items={sum(len(t["items"]) for t in catalog)}')
if __name__=='__main__': main()
