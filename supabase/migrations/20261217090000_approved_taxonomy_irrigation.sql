-- Approved taxonomy (handover phase 3): Irrigation as its own service class,
-- approved display labels, and defaults that follow the checklist's own
-- category (sites.checklist_category) as well as its service type. Additive: no term, assignment, inspection or photo is deleted;
-- codes stay unchanged, so existing filters and reports keep working.

create or replace function public.checklist_filter_seed(p_org uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare sector uuid; hard uuid; soft uuid; irr uuid; dep uuid; v_service uuid;
 v_code text;v_en text;v_ar text;v_dept record;v_cov record;
begin
 if not exists(select 1 from public.organizations where id=p_org) then
  raise exception 'organization not found';end if;
 insert into public.checklist_filter_terms(organization_id,dimension,code,name_en,name_ar,sort_order)
 values(p_org,'sector','facilities','Facilities Management','إدارة المرافق',10)
 on conflict do nothing;
 select id into sector from public.checklist_filter_terms
 where organization_id=p_org and dimension='sector' and code='facilities';
 insert into public.checklist_filter_terms(organization_id,dimension,parent_id,code,name_en,name_ar,sort_order)
 values(p_org,'service_class',sector,'hard','Hard Services','الخدمات الفنية',10),
       (p_org,'service_class',sector,'soft','Soft Services','الخدمات اللينة',20),
       (p_org,'service_class',sector,'irrigation','Irrigation','الري',30)
 on conflict do nothing;
 select id into hard from public.checklist_filter_terms
 where organization_id=p_org and dimension='service_class' and parent_id=sector and code='hard';
 select id into soft from public.checklist_filter_terms
 where organization_id=p_org and dimension='service_class' and parent_id=sector and code='soft';
 select id into irr from public.checklist_filter_terms
 where organization_id=p_org and dimension='service_class' and parent_id=sector and code='irrigation';
 insert into public.checklist_filter_terms(organization_id,dimension,parent_id,code,name_en,name_ar,sort_order)
 values(p_org,'department',hard,'general','Facility Maintenance','صيانة المرافق',10),
 (p_org,'department',soft,'cleaning','Cleaning','النظافة',10),
 (p_org,'department',soft,'hospitality','Pantry / Hospitality','البانتري / الضيافة',20),
 (p_org,'department',irr,'irrigation','Irrigation','الري',10)
 on conflict do nothing;
 for v_dept in select id,code from public.checklist_filter_terms
 where organization_id=p_org and dimension='department' and parent_id in (hard,soft,irr)
 loop
  insert into public.checklist_filter_terms(organization_id,dimension,parent_id,code,name_en,name_ar,sort_order)
  values(p_org,'coverage',v_dept.id,'general','Other areas','مناطق أخرى',10),
  (p_org,'coverage',v_dept.id,'washrooms','Toilets','دورات المياه',20),
  (p_org,'coverage',v_dept.id,'kitchens','Kitchens','المطابخ',30),
  (p_org,'coverage',v_dept.id,'pantries','Pantries','البانتري',40),
  (p_org,'coverage',v_dept.id,'offices','Offices','المكاتب',50),
  (p_org,'coverage',v_dept.id,'corridors','Corridors','الممرات',60),
  (p_org,'coverage',v_dept.id,'prayer_halls','Prayer halls','قاعات الصلاة',70),
  (p_org,'coverage',v_dept.id,'plant_rooms','Technical rooms','الغرف الفنية',80),
  (p_org,'coverage',v_dept.id,'lobbies','Lobbies','الردهات',90),
  (p_org,'coverage',v_dept.id,'parking','Parking','مواقف السيارات',100),
  (p_org,'coverage',v_dept.id,'roofs','Roofs','الأسطح',110),
  (p_org,'coverage',v_dept.id,'stores','Stores','المخازن',120)
  on conflict do nothing;
 end loop;
 insert into public.checklist_filter_terms(organization_id,dimension,code,name_en,name_ar,sort_order)
 values(p_org,'document_kind','checklist','Daily Checklist','قائمة فحص يومية',10),
 (p_org,'document_kind','ppm','Planned Preventive Maintenance','الصيانة الوقائية',20),
 (p_org,'document_kind','safety','Safety Inspection','فحص السلامة',30),
 (p_org,'document_kind','inspection','Inspection','تفتيش',40),
 (p_org,'document_kind','audit','Audit','تدقيق',50),
 (p_org,'document_kind','risk_assessment','Risk Assessment','تقييم المخاطر',60),
 (p_org,'document_kind','method_statement','Method Statement','طريقة تنفيذ العمل',70),
 (p_org,'document_kind','itp','Inspection & Test Plan','خطة الفحص والاختبار',80),
 (p_org,'document_kind','ncr','Nonconformity','عدم المطابقة',90)
 on conflict do nothing;
end;
$$;

-- Add the new Irrigation branch to every existing organization.
do $$ declare org record;begin
 for org in select id from public.organizations loop
  perform public.checklist_filter_seed(org.id);
 end loop;
end $$;

-- Refresh labels only where an organization still has the untouched default,
-- so names an organization chose for itself are kept.
update public.checklist_filter_terms t set name_en=v.new_en,name_ar=v.new_ar
from (values
 ('department','general','General','عام','Facility Maintenance','صيانة المرافق'),
 ('department','hospitality','Hospitality','الضيافة','Pantry / Hospitality','البانتري / الضيافة'),
 ('coverage','general','Whole building / General','عام / كامل المبنى','Other areas','مناطق أخرى'),
 ('coverage','washrooms','Washrooms','الحمامات','Toilets','دورات المياه'),
 ('coverage','plant_rooms','Plant rooms','غرف المعدات','Technical rooms','الغرف الفنية')
) as v(dimension,code,old_en,old_ar,new_en,new_ar)
where t.dimension=v.dimension and t.code=v.code
 and t.name_en=v.old_en and t.name_ar=v.old_ar;

-- Service class and department for a checklist, from its service type and the
-- category of its checklist record. Unknown values keep the old default.
create or replace function public.checklist_filter_default_branch(
 p_service_type text,p_category text,out service_code text,out dept_code text)
language sql immutable set search_path=public,pg_temp as $$
 select case
   when p_category='irrigation' then 'irrigation'
   when p_category in ('hygiene','pantry','food')
     or p_service_type in ('cleaning','hygiene','soft_services') then 'soft'
   else 'hard' end,
  case
   when p_category='irrigation' then 'irrigation'
   when p_category in ('pantry','food') then 'hospitality'
   when p_category='hygiene'
     or p_service_type in ('cleaning','hygiene','soft_services') then 'cleaning'
   else 'general' end
$$;

create or replace function public.checklist_filter_default_assignment()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare sec uuid;svc uuid;dept uuid;cov uuid;kind uuid;
 v_category text;b record;
begin
 perform public.checklist_filter_seed(new.organization_id);
 select checklist_category into v_category from public.sites
 where id=new.legacy_site_id;
 select * into b from public.checklist_filter_default_branch(new.service_type_code,v_category);
 select id into sec from public.checklist_filter_terms
 where organization_id=new.organization_id and dimension='sector' and code='facilities';
 select id into svc from public.checklist_filter_terms
 where organization_id=new.organization_id and dimension='service_class'
 and parent_id=sec and code=b.service_code;
 select id into dept from public.checklist_filter_terms
 where organization_id=new.organization_id and dimension='department'
 and parent_id=svc and code=b.dept_code;
 select id into cov from public.checklist_filter_terms
 where organization_id=new.organization_id and dimension='coverage'
 and parent_id=dept and code='general';
 select id into kind from public.checklist_filter_terms
 where organization_id=new.organization_id and dimension='document_kind'
 and code=case when new.service_type_code='safety' then 'safety' else 'checklist' end;
 insert into public.checklist_assignment_facets
  (assignment_id,organization_id,sector_id,service_class_id,department_id,coverage_id,document_kind_id)
 values(new.id,new.organization_id,sec,svc,dept,cov,kind)
 on conflict (assignment_id) do nothing;
 return new;
end;$$;

-- Re-place only system-assigned defaults (never edited by a person) whose
-- branch differs from the one their category gives; the coverage code is kept.
-- Kept as a function so the integration test exercises the same statement.
create or replace function public.checklist_filter_rebranch_defaults()
returns integer language plpgsql security definer set search_path=public,pg_temp as $$
declare moved integer;
begin
 update public.checklist_assignment_facets f
 set service_class_id=newc.id,department_id=newd.id,coverage_id=newv.id
 from public.checklist_assignments a
  join public.sites legacy on legacy.id=a.legacy_site_id
  cross join lateral public.checklist_filter_default_branch(
    a.service_type_code,legacy.checklist_category) b,
  public.checklist_filter_terms oldv,
  public.checklist_filter_terms newc,
  public.checklist_filter_terms newd,
  public.checklist_filter_terms newv
 where a.id=f.assignment_id and f.updated_by is null
  and legacy.checklist_category in ('irrigation','hygiene','pantry','food')
  and oldv.id=f.coverage_id
  and newc.organization_id=f.organization_id and newc.dimension='service_class'
  and newc.parent_id=f.sector_id and newc.code=b.service_code
  and newd.organization_id=f.organization_id and newd.dimension='department'
  and newd.parent_id=newc.id and newd.code=b.dept_code
  and newv.organization_id=f.organization_id and newv.dimension='coverage'
  and newv.parent_id=newd.id and newv.code=oldv.code
  and f.department_id<>newd.id;
 get diagnostics moved=row_count;
 return moved;
end;$$;
revoke all on function public.checklist_filter_rebranch_defaults(),
 public.checklist_filter_default_branch(text,text)
 from public,anon,authenticated;
select public.checklist_filter_rebranch_defaults();
