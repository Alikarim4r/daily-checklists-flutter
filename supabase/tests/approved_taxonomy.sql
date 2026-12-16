-- Integration test for 20261217090000_approved_taxonomy_irrigation.sql.
-- Runs on a throwaway database after workflow_smoke.sql; everything is rolled back.
begin;
do $$
declare
  v_org uuid := '71000000-0000-4000-8000-000000000001';
  v_loc uuid := '71000000-0000-4000-8000-000000000010';
  v_building uuid; v_floor uuid; v_area uuid;
  v_site uuid; v_assignment uuid; v_moved integer;
  v_category text; v_dept text; v_class text; v_label text;
  v_expect record;
begin
  insert into public.organizations (id, name_en, name_ar)
  values (v_org, 'Taxonomy Org', 'جهة التصنيف');

  -- Approved labels and the Irrigation branch exist for a new organization.
  for v_expect in
    select * from (values
      ('service_class', 'irrigation', 'Irrigation'),
      ('department', 'irrigation', 'Irrigation'),
      ('department', 'general', 'Facility Maintenance'),
      ('department', 'hospitality', 'Pantry / Hospitality')
    ) as t(dimension, code, name_en)
  loop
    if not exists (
      select 1 from public.checklist_filter_terms
      where organization_id = v_org and dimension = v_expect.dimension
        and code = v_expect.code and name_en = v_expect.name_en
    ) then
      raise exception 'missing % % "%"', v_expect.dimension, v_expect.code, v_expect.name_en;
    end if;
  end loop;
  for v_label in
    select distinct name_en from public.checklist_filter_terms
    where organization_id = v_org and dimension = 'coverage'
      and code in ('washrooms', 'plant_rooms', 'general')
  loop
    if v_label not in ('Toilets', 'Technical rooms', 'Other areas') then
      raise exception 'unexpected coverage label %', v_label;
    end if;
  end loop;

  insert into public.sites (id, organization_id, name_en, name_ar, building_code, checklist_type)
  values (v_loc, v_org, 'Taxonomy Location', 'موقع التصنيف', 'TAX-LOC', 'TAX_LOC');
  insert into public.facility_buildings (site_id, code, name_en)
  values (v_loc, 'B1', 'Building 1') returning id into v_building;
  insert into public.facility_floors (building_id, code, name_en, level_number)
  values (v_building, 'GF', 'Ground floor', 0) returning id into v_floor;
  insert into public.facility_areas (floor_id, code, name_en, area_type)
  values (v_floor, 'A1', 'Garden', 'other') returning id into v_area;

  -- A new checklist takes its branch from its category.
  for v_expect in
    select * from (values
      ('irrigation', 'maintenance', 'irrigation', 'irrigation'),
      ('pantry', 'other', 'soft', 'hospitality'),
      ('food', 'other', 'soft', 'hospitality'),
      ('hygiene', 'other', 'soft', 'cleaning'),
      ('general', 'cleaning', 'soft', 'cleaning'),
      ('general', 'maintenance', 'hard', 'general')
    ) as t(category, service_type, class_code, dept_code)
  loop
    v_site := gen_random_uuid();
    insert into public.sites (id, organization_id, name_en, name_ar, building_code,
      checklist_type, checklist_category)
    values (v_site, v_org, 'Checklist ' || v_expect.category, 'قائمة',
      'TAX-' || left(v_site::text, 8), 'TAX_' || upper(left(v_site::text, 8)),
      v_expect.category);
    select id into v_assignment from public.checklist_assignments
    where legacy_site_id = v_site;
    if v_assignment is null then
      insert into public.checklist_assignments (organization_id, site_id, building_id,
        floor_id, area_id, name_en, service_type_code, legacy_site_id)
      values (v_org, v_loc, v_building, v_floor, v_area, 'Checklist',
        v_expect.service_type, v_site)
      returning id into v_assignment;
    else
      raise exception 'site insert unexpectedly created an assignment';
    end if;
    select c.code, d.code into v_class, v_dept
    from public.checklist_assignment_facets f
    join public.checklist_filter_terms c on c.id = f.service_class_id
    join public.checklist_filter_terms d on d.id = f.department_id
    where f.assignment_id = v_assignment;
    if v_class is distinct from v_expect.class_code or v_dept is distinct from v_expect.dept_code then
      raise exception 'category % service % got %/% expected %/%', v_expect.category,
        v_expect.service_type, v_class, v_dept, v_expect.class_code, v_expect.dept_code;
    end if;
  end loop;

  -- Backfill: a system default left in Hard Services moves to its category's
  -- branch; one a person classified stays where that person put it.
  select f.assignment_id into v_assignment
  from public.checklist_assignment_facets f
  join public.checklist_assignments a on a.id = f.assignment_id
  join public.sites s on s.id = a.legacy_site_id
  where s.organization_id = v_org and s.checklist_category = 'irrigation';
  update public.checklist_assignment_facets f
  set service_class_id = c.id, department_id = d.id, coverage_id = v.id
  from public.checklist_filter_terms c, public.checklist_filter_terms d,
       public.checklist_filter_terms v
  where f.assignment_id = v_assignment
    and c.organization_id = v_org and c.dimension = 'service_class' and c.code = 'hard'
    and d.parent_id = c.id and d.code = 'general'
    and v.parent_id = d.id and v.code = 'general';
  v_moved := public.checklist_filter_rebranch_defaults();
  select d.code into v_dept from public.checklist_assignment_facets f
  join public.checklist_filter_terms d on d.id = f.department_id
  where f.assignment_id = v_assignment;
  if v_moved < 1 or v_dept <> 'irrigation' then
    raise exception 'rebranch did not move the default (moved %, dept %)', v_moved, v_dept;
  end if;
  update public.checklist_assignment_facets f
  set service_class_id = c.id, department_id = d.id, coverage_id = v.id,
      updated_by = (select id from public.profiles limit 1)
  from public.checklist_filter_terms c, public.checklist_filter_terms d,
       public.checklist_filter_terms v
  where f.assignment_id = v_assignment
    and c.organization_id = v_org and c.dimension = 'service_class' and c.code = 'hard'
    and d.parent_id = c.id and d.code = 'general'
    and v.parent_id = d.id and v.code = 'general';
  if exists (select 1 from public.checklist_assignment_facets
             where assignment_id = v_assignment and updated_by is not null) then
    perform public.checklist_filter_rebranch_defaults();
    select d.code into v_dept from public.checklist_assignment_facets f
    join public.checklist_filter_terms d on d.id = f.department_id
    where f.assignment_id = v_assignment;
    if v_dept <> 'general' then
      raise exception 'rebranch moved a classification a person chose';
    end if;
  else
    raise notice 'no profile row; person-edited case not exercised';
  end if;
end $$;
rollback;
