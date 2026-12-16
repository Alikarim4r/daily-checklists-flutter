-- Initial professional checklist library catalog.
-- Prices are catalog hints; Android purchase price is authoritative from Google Play.

insert into public.checklist_library_categories
  (slug, name_en, name_ar, icon_key, sort_order)
values
  ('education', 'Education', 'التعليم', 'school', 10),
  ('hygiene', 'Hygiene & Welfare', 'النظافة والخدمات', 'washroom', 20),
  ('workplace', 'Workplace', 'بيئة العمل', 'work', 30),
  ('worship', 'Worship Facilities', 'دور العبادة', 'mosque', 40),
  ('leisure', 'Leisure & Public Venues', 'الترفيه والمرافق العامة', 'pool', 50),
  ('technical', 'Technical Spaces', 'المساحات الفنية', 'engineering', 60),
  ('healthcare', 'Healthcare', 'الرعاية الصحية', 'medical', 70),
  ('storage', 'Storage & Logistics', 'التخزين واللوجستيات', 'warehouse', 80),
  ('outdoor', 'Outdoor Areas', 'المناطق الخارجية', 'outdoor', 90)
on conflict (slug) do update set
  name_en = excluded.name_en, name_ar = excluded.name_ar,
  icon_key = excluded.icon_key, sort_order = excluded.sort_order,
  is_active = true;
with seed(category_slug, slug, name_en, name_ar, description_en, description_ar,
          access_model, minimum_plan_tier, product_id, price_minor, languages, sort_order) as (
  values
  ('education','school_daily_facilities','School Daily Facilities','الفحص اليومي لمرافق المدارس',
   'Daily facilities, safety and learning-environment inspection for schools.',
   'فحص يومي للمرافق والسلامة وبيئة التعلم في المدارس.',
   'starter_included','starter',null,null,array['en','ar'],10),
  ('hygiene','washroom_hygiene_safety','Washroom Hygiene & Safety','نظافة وسلامة دورات المياه',
   'Sanitary, plumbing, hygiene and user-safety checklist for washrooms.',
   'قائمة احترافية للصحة والسباكة والنظافة وسلامة مستخدمي دورات المياه.',
   'starter_included','starter',null,null,array['en','ar','bn','hi','ml','tl','ta'],20),
  ('hygiene','pantry_kitchenette','Pantry / Kitchenette','البانتري والمطبخ الصغير',
   'Food-area housekeeping, appliance, electrical and plumbing checks.',
   'فحوص النظافة والأجهزة والكهرباء والسباكة في البانتري والمطابخ الصغيرة.',
   'starter_included','starter',null,null,array['en','ar'],30),
  ('workplace','office_area','Office Area','مناطق المكاتب',
   'Daily condition, comfort, safety and housekeeping checks for offices.',
   'فحص يومي للحالة والراحة والسلامة والنظافة في مناطق المكاتب.',
   'starter_included','starter',null,null,array['en','ar'],40),
  ('worship','prayer_hall','Prayer Hall / Mosque','المصلى / المسجد',
   'Facilities, life-safety, HVAC and worship-area inspection.',
   'فحص المرافق وسلامة الأرواح والتكييف ومنطقة العبادة.',
   'starter_included','starter',null,null,array['en','ar','bn','hi','ml','tl','ta'],50),
  ('leisure','swimming_pool','Swimming Pool','المسبح',
   'Pool water, plant, deck, life-safety and public-area inspection.',
   'فحص مياه المسبح والمحطة والمحيط وسلامة الأرواح والمناطق العامة.',
   'premium','starter','checklib_swimming_pool',3900,array['en','ar'],60),
  ('leisure','theatre_auditorium','Theatre / Auditorium','المسرح / القاعة',
   'Audience safety, seating, stage, AV, emergency and building-condition checks.',
   'فحص سلامة الجمهور والمقاعد والمنصة والأنظمة السمعية والطوارئ وحالة المبنى.',
   'premium','starter','checklib_theatre_auditorium',3900,array['en','ar'],70),
  ('technical','mechanical_plant_room','Mechanical Plant Room','غرفة المعدات الميكانيكية',
   'Professional HVAC, pumps, valves, leaks, housekeeping and safety inspection.',
   'فحص احترافي للتكييف والمضخات والمحابس والتسربات والنظافة والسلامة.',
   'premium','starter','checklib_mechanical_plant',4900,array['en','ar'],80),
  ('technical','electrical_room','Electrical Room','غرفة الكهرباء',
   'Electrical-panel, access, temperature, housekeeping and life-safety inspection.',
   'فحص اللوحات الكهربائية والوصول والحرارة والنظافة وسلامة الأرواح.',
   'premium','starter','checklib_electrical_room',4900,array['en','ar'],90),
  ('storage','warehouse_storage','Warehouse / Storage','المستودع / التخزين',
   'Racking, aisles, stored goods, fire safety and housekeeping inspection.',
   'فحص الأرفف والممرات والمواد المخزنة والسلامة من الحريق والنظافة.',
   'premium','starter','checklib_warehouse_storage',2900,array['en','ar'],100),
  ('leisure','gym_fitness','Gym / Fitness Area','النادي الرياضي / اللياقة',
   'Equipment, flooring, ventilation, hygiene and user-safety inspection.',
   'فحص المعدات والأرضيات والتهوية والنظافة وسلامة المستخدمين.',
   'premium','starter','checklib_gym_fitness',2900,array['en','ar'],110),
  ('healthcare','clinic_first_aid','Clinic / First Aid Room','العيادة / غرفة الإسعافات',
   'Room readiness, emergency equipment, hygiene, storage and safety checks.',
   'فحص جاهزية الغرفة ومعدات الطوارئ والنظافة والتخزين والسلامة.',
   'premium','starter','checklib_clinic_first_aid',3900,array['en','ar'],120),
  ('technical','server_data_room','Server / Data Room','غرفة السيرفرات / البيانات',
   'Cooling, power, access, alarms, cabling and environmental inspection.',
   'فحص التبريد والطاقة والوصول والإنذارات والكابلات والبيئة.',
   'premium','starter','checklib_server_data_room',4900,array['en','ar'],130),
  ('outdoor','playground_outdoor','Playground / Outdoor Area','منطقة الألعاب / الخارجية',
   'Play equipment, surfacing, fencing, lighting and public-safety inspection.',
   'فحص معدات اللعب والأسطح والأسوار والإنارة والسلامة العامة.',
   'premium','starter','checklib_playground_outdoor',2900,array['en','ar'],140)
)
insert into public.checklist_library_templates (
  category_id, slug, version_number, name_en, name_ar,
  description_en, description_ar, facility_tags, languages,
  access_model, minimum_plan_tier, google_play_product_id,
  list_price_minor, list_price_currency, is_published, published_at, sort_order
)
select c.id, s.slug, 1, s.name_en, s.name_ar,
       s.description_en, s.description_ar, array[s.category_slug], s.languages,
       s.access_model, s.minimum_plan_tier, s.product_id,
       s.price_minor, 'QAR', true, now(), s.sort_order
from seed s
join public.checklist_library_categories c on c.slug = s.category_slug
on conflict (slug) do update set
  category_id = excluded.category_id,
  name_en = excluded.name_en, name_ar = excluded.name_ar,
  description_en = excluded.description_en, description_ar = excluded.description_ar,
  languages = excluded.languages, access_model = excluded.access_model,
  minimum_plan_tier = excluded.minimum_plan_tier,
  google_play_product_id = excluded.google_play_product_id,
  list_price_minor = excluded.list_price_minor,
  is_published = true, published_at = coalesce(public.checklist_library_templates.published_at, now()),
  sort_order = excluded.sort_order;
with item_seed(template_slug, item_index, default_answer, description_en, description_ar, overdue_days) as (
  values
  ('school_daily_facilities',1,'Y','Lighting — Are classrooms, corridors and common-area lights operating without flicker or failed lamps?','الإنارة — هل تعمل إنارة الفصول والممرات والمناطق المشتركة دون وميض أو مصابيح متوقفة؟',2),
  ('school_daily_facilities',2,'Y','HVAC — Are occupied learning spaces comfortable, ventilated and free from abnormal AC noise or alarms?','التكييف — هل مساحات التعلم المستخدمة مريحة وجيدة التهوية وخالية من أصوات التكييف غير الطبيعية أو الإنذارات؟',2),
  ('school_daily_facilities',3,'Y','Life safety — Are exits, escape routes, emergency lights and fire points visible and unobstructed?','سلامة الأرواح — هل المخارج ومسارات الهروب وإنارة الطوارئ ونقاط الحريق ظاهرة وخالية من العوائق؟',1),
  ('school_daily_facilities',4,'Y','Doors and glazing — Are doors, handles, closers and accessible glazing safe, secure and undamaged?','الأبواب والزجاج — هل الأبواب والمقابض والغوالق والزجاج المتاح آمنة ومثبتة وخالية من التلف؟',2),
  ('school_daily_facilities',5,'Y','Welfare — Are washrooms available, supplied with water and soap, clean, dry and free from leakage?','الخدمات — هل دورات المياه متاحة وبها مياه وصابون ونظيفة وجافة وخالية من التسرب؟',1),
  ('school_daily_facilities',6,'Y','Furniture and circulation — Are desks, chairs, stairs and walkways stable and free from trip or sharp-edge hazards?','الأثاث والحركة — هل الطاولات والكراسي والسلالم والممرات ثابتة وخالية من مخاطر التعثر أو الحواف الحادة؟',2),
  ('pantry_kitchenette',1,'Y','Hygiene — Are worktops, sinks, cabinets and food-contact surfaces clean and free from residue or pests?','النظافة — هل أسطح العمل والأحواض والخزائن والأسطح الملامسة للطعام نظيفة وخالية من البقايا أو الآفات؟',1),
  ('pantry_kitchenette',2,'Y','Plumbing — Are taps, traps, flexible hoses and visible connections dry and free from leakage?','السباكة — هل الحنفيات والسيفونات والخراطيم المرنة والوصلات الظاهرة جافة وخالية من التسرب؟',1),
  ('pantry_kitchenette',3,'Y','Cold storage — Are refrigerators operating normally, clean, closing correctly and maintaining safe temperature?','التبريد — هل الثلاجات تعمل بصورة طبيعية ونظيفة وتغلق جيداً وتحافظ على درجة حرارة آمنة؟',1),
  ('pantry_kitchenette',4,'Y','Appliances — Are kettles, microwaves and other appliances intact, stable and free from damaged cords or overheating?','الأجهزة — هل الغلايات والميكروويف والأجهزة الأخرى سليمة وثابتة وخالية من أسلاك تالفة أو سخونة زائدة؟',1),
  ('pantry_kitchenette',5,'Y','Electrical — Are sockets, switches and plugs secure, dry and free from burn marks or exposed wiring?','الكهرباء — هل المقابس والمفاتيح والقوابس مثبتة وجافة وخالية من آثار الاحتراق أو الأسلاك المكشوفة؟',1),
  ('pantry_kitchenette',6,'Y','Waste and pests — Are bins covered and emptied, with no food waste accumulation or evidence of pests?','النفايات والآفات — هل الحاويات مغطاة ومفرغة ولا توجد مخلفات طعام متراكمة أو دلائل على الآفات؟',1),
  ('office_area',1,'Y','Lighting — Is general and task lighting adequate and free from failed or flickering lamps?','الإنارة — هل الإنارة العامة وإنارة العمل كافية وخالية من المصابيح المتوقفة أو الوميض؟',2),
  ('office_area',2,'Y','Comfort — Are temperature, ventilation and air distribution comfortable with no active HVAC alarm?','الراحة — هل درجة الحرارة والتهوية وتوزيع الهواء مريحة دون إنذار تكييف نشط؟',2),
  ('office_area',3,'Y','Electrical — Are power outlets, floor boxes and extension leads secure and free from overload or damage?','الكهرباء — هل مخارج الكهرباء وعلب الأرضية والتوصيلات الإضافية آمنة وخالية من التحميل الزائد أو التلف؟',1),
  ('office_area',4,'Y','Furniture — Are desks, chairs, storage units and partitions stable, serviceable and free from sharp damage?','الأثاث — هل المكاتب والكراسي ووحدات التخزين والقواطع ثابتة وصالحة وخالية من التلف الحاد؟',3),
  ('office_area',5,'Y','Egress — Are corridors, doors and escape routes clear of storage, cables and trip hazards?','الإخلاء — هل الممرات والأبواب ومسارات الهروب خالية من التخزين والكابلات ومخاطر التعثر؟',1),
  ('office_area',6,'Y','Building condition — Are ceilings, walls, windows and floors free from active leaks, loose finishes or unsafe damage?','حالة المبنى — هل الأسقف والجدران والنوافذ والأرضيات خالية من التسربات النشطة أو التشطيبات المفككة أو التلف غير الآمن؟',2),
  ('swimming_pool',1,'Y','Pool water — Is the water visibly clear and are recorded disinfectant and pH readings within the approved operating range?','مياه المسبح — هل المياه صافية بصرياً وهل قراءات المطهر والأس الهيدروجيني ضمن نطاق التشغيل المعتمد؟',1),
  ('swimming_pool',2,'Y','Life safety — Are rescue rings, reaching poles, depth markings and required safety signs present and accessible?','سلامة الأرواح — هل أطواق الإنقاذ وعصي الوصول وعلامات العمق ولوحات السلامة المطلوبة موجودة ويمكن الوصول إليها؟',1),
  ('swimming_pool',3,'Y','Pool deck — Is the deck clean, slip-resistant and free from standing water, broken tiles or trip hazards?','محيط المسبح — هل الأرضية نظيفة ومقاومة للانزلاق وخالية من تجمع المياه أو البلاط المكسور أو مخاطر التعثر؟',1),
  ('swimming_pool',4,'Y','Drainage and fittings — Are drains, gratings, ladders, handrails and covers complete, secure and undamaged?','الصرف والتجهيزات — هل المصارف والشبكات والسلالم والدرابزين والأغطية مكتملة ومثبتة وخالية من التلف؟',2),
  ('swimming_pool',5,'Y','Plant operation — Are circulation pumps, filters, valves and visible pipework operating without abnormal vibration or leakage?','تشغيل المحطة — هل مضخات التدوير والفلاتر والمحابس والأنابيب الظاهرة تعمل دون اهتزاز غير طبيعي أو تسرب؟',1),
  ('swimming_pool',6,'Y','Chemicals — Are pool chemicals labelled, segregated, secured, ventilated and free from incompatible storage?','المواد الكيميائية — هل مواد المسبح معنونة ومفصولة ومؤمنة وجيدة التهوية وخالية من التخزين غير المتوافق؟',1),
  ('theatre_auditorium',1,'Y','Egress — Are aisles, exit doors, illuminated exit signs and escape routes clear and fully functional?','الإخلاء — هل الممرات وأبواب الخروج ولوحات المخارج المضيئة ومسارات الهروب خالية من العوائق وتعمل بالكامل؟',1),
  ('theatre_auditorium',2,'Y','Emergency lighting — Does emergency lighting illuminate required audience, stage and exit areas during test?','إنارة الطوارئ — هل تضيء إنارة الطوارئ مناطق الجمهور والمنصة والمخارج المطلوبة عند الاختبار؟',1),
  ('theatre_auditorium',3,'Y','Seating — Are seats, rows, fixings and accessible positions stable, complete and free from sharp damage?','المقاعد — هل المقاعد والصفوف والتثبيتات والمواقع المخصصة ثابتة ومكتملة وخالية من التلف الحاد؟',2),
  ('theatre_auditorium',4,'Y','Stage — Are stage edges, stairs, handrails, curtains and accessible technical areas safe and secure?','المنصة — هل حواف المنصة والسلالم والدرابزين والستائر والمناطق الفنية المتاحة آمنة ومثبتة؟',1),
  ('theatre_auditorium',5,'Y','AV systems — Are microphones, speakers, displays, control racks and cabling operating without active fault?','الأنظمة السمعية والبصرية — هل الميكروفونات والسماعات والشاشات ورفوف التحكم والكابلات تعمل دون عطل نشط؟',2),
  ('theatre_auditorium',6,'Y','Fire safety — Are extinguishers, alarm devices and fire doors accessible, intact and within service condition?','السلامة من الحريق — هل الطفايات وأجهزة الإنذار وأبواب الحريق متاحة وسليمة وضمن حالة الصيانة؟',1),
  ('mechanical_plant_room',1,'Y','Leaks — Are pumps, valves, strainers, joints and equipment bases free from active water, oil or refrigerant leakage?','التسربات — هل المضخات والمحابس والمصافي والوصلات وقواعد المعدات خالية من تسربات المياه أو الزيت أو وسيط التبريد؟',1),
  ('mechanical_plant_room',2,'Y','Rotating equipment — Are pumps, fans and motors operating without abnormal noise, vibration, heat or smell?','المعدات الدوارة — هل المضخات والمراوح والمحركات تعمل دون ضجيج أو اهتزاز أو حرارة أو رائحة غير طبيعية؟',1),
  ('mechanical_plant_room',3,'Y','Guards and supports — Are coupling guards, belts, supports, anchors and insulation secure and complete?','الحواجز والدعامات — هل حواجز الوصلات والسيور والدعامات والمراسي والعزل مثبتة ومكتملة؟',2),
  ('mechanical_plant_room',4,'Y','Instrumentation — Are gauges, sensors, indicators and local panels readable and free from active alarm?','أجهزة القياس — هل العدادات والحساسات والمؤشرات واللوحات المحلية مقروءة وخالية من إنذار نشط؟',1),
  ('mechanical_plant_room',5,'Y','Housekeeping — Are floors dry, access routes clear and stored materials kept away from operating equipment?','النظافة — هل الأرضيات جافة ومسارات الوصول خالية والمواد المخزنة بعيدة عن المعدات العاملة؟',1),
  ('mechanical_plant_room',6,'Y','Safety access — Are emergency stops, lighting, ventilation and required fire equipment accessible and serviceable?','الوصول الآمن — هل مفاتيح الإيقاف الطارئ والإنارة والتهوية ومعدات الحريق المطلوبة متاحة وصالحة؟',1),
  ('electrical_room',1,'Y','Panels — Are switchboards and distribution panels closed, secured, labelled and free from active trip or alarm?','اللوحات — هل لوحات التوزيع مغلقة ومؤمنة ومعنونة وخالية من فصل أو إنذار نشط؟',1),
  ('electrical_room',2,'Y','Environment — Is room temperature acceptable with ventilation or cooling operating normally?','البيئة — هل درجة حرارة الغرفة مقبولة والتهوية أو التبريد يعملان بصورة طبيعية؟',1),
  ('electrical_room',3,'Y','Electrical condition — Are panels, breakers, cables and terminations free from visible overheating, burn marks or damage?','الحالة الكهربائية — هل اللوحات والقواطع والكابلات والنهايات خالية من السخونة الظاهرة أو آثار الاحتراق أو التلف؟',1),
  ('electrical_room',4,'Y','Clearances — Are statutory working clearances and panel access zones free from storage and obstruction?','الخلوصات — هل مساحات العمل النظامية ومناطق الوصول إلى اللوحات خالية من التخزين والعوائق؟',1),
  ('electrical_room',5,'Y','Safety — Are insulating mats, warning signs and required electrical fire extinguisher present and serviceable?','السلامة — هل الحصائر العازلة ولوحات التحذير وطفاية الحريق المناسبة للكهرباء موجودة وصالحة؟',1),
  ('electrical_room',6,'Y','Water ingress — Is the room free from roof, pipe, wall or floor water ingress and condensation risk?','دخول المياه — هل الغرفة خالية من تسرب المياه من السقف أو الأنابيب أو الجدران أو الأرضية ومخاطر التكثف؟',1),
  ('warehouse_storage',1,'Y','Racking — Are racks upright, anchored, undamaged and used within displayed load limits?','الأرفف — هل الأرفف مستقيمة ومثبتة وخالية من التلف وتستخدم ضمن حدود الأحمال المعلنة؟',1),
  ('warehouse_storage',2,'Y','Aisles — Are pedestrian and material-handling aisles marked, clear and free from trip hazards?','الممرات — هل ممرات المشاة ومناولة المواد محددة وخالية من العوائق ومخاطر التعثر؟',1),
  ('warehouse_storage',3,'Y','Stacking — Are goods stable, within safe height, separated as required and not obstructing sprinklers or lights?','الرص — هل المواد مستقرة وضمن ارتفاع آمن ومفصولة حسب المطلوب ولا تعيق الرشاشات أو الإنارة؟',1),
  ('warehouse_storage',4,'Y','Fire safety — Are extinguishers, hose reels, alarm points and fire exits visible and accessible?','السلامة من الحريق — هل الطفايات وخراطيم الحريق ونقاط الإنذار ومخارج الحريق ظاهرة ويمكن الوصول إليها؟',1),
  ('warehouse_storage',5,'Y','Exits — Are emergency doors, signs and routes clear, unlocked where required and free from stored goods?','المخارج — هل أبواب الطوارئ واللوحات والمسارات خالية وغير مقفلة حيث يلزم وبعيدة عن المواد المخزنة؟',1),
  ('warehouse_storage',6,'Y','Housekeeping and pests — Are floors clean and dry with no waste accumulation, spillage or pest evidence?','النظافة والآفات — هل الأرضيات نظيفة وجافة ولا يوجد تراكم نفايات أو انسكابات أو دلائل على الآفات؟',2),
  ('gym_fitness',1,'Y','Exercise equipment — Are machines, benches and free-weight equipment stable, complete and free from damaged parts?','معدات التمرين — هل الأجهزة والمقاعد والأوزان الحرة ثابتة ومكتملة وخالية من الأجزاء التالفة؟',1),
  ('gym_fitness',2,'Y','Flooring — Are sports and circulation surfaces secure, dry and free from lifting edges, tears or trip hazards?','الأرضيات — هل أسطح الرياضة والحركة مثبتة وجافة وخالية من الحواف المرتفعة أو التمزق أو مخاطر التعثر؟',1),
  ('gym_fitness',3,'Y','Ventilation — Is temperature comfortable and ventilation operating without abnormal odor or active alarm?','التهوية — هل درجة الحرارة مريحة والتهوية تعمل دون روائح غير طبيعية أو إنذار نشط؟',2),
  ('gym_fitness',4,'Y','Lighting — Is lighting adequate for activity with no failed, flickering or exposed fittings?','الإنارة — هل الإنارة كافية للنشاط دون وحدات متوقفة أو وميض أو تجهيزات مكشوفة؟',2),
  ('gym_fitness',5,'Y','Hygiene — Are high-touch equipment, drinking points and shared areas clean and supplied as required?','النظافة — هل المعدات كثيرة اللمس ونقاط الشرب والمناطق المشتركة نظيفة ومزودة بالمواد المطلوبة؟',1),
  ('gym_fitness',6,'Y','Egress — Are emergency exits, circulation routes and fire equipment visible and unobstructed?','الإخلاء — هل مخارج الطوارئ ومسارات الحركة ومعدات الحريق ظاهرة وخالية من العوائق؟',1),
  ('clinic_first_aid',1,'Y','First-aid stock — Are required supplies present, sealed where applicable and within expiry date?','مخزون الإسعافات — هل المستلزمات المطلوبة موجودة ومختومة حيث يلزم وضمن تاريخ الصلاحية؟',1),
  ('clinic_first_aid',2,'Y','Emergency equipment — Is emergency-response equipment complete, accessible and ready for use?','معدات الطوارئ — هل معدات الاستجابة للطوارئ مكتملة ويمكن الوصول إليها وجاهزة للاستخدام؟',1),
  ('clinic_first_aid',3,'Y','Hygiene — Are handwashing, clinical surfaces and waste arrangements clean, supplied and serviceable?','النظافة — هل مرافق غسل اليدين والأسطح السريرية وترتيبات النفايات نظيفة ومزودة وصالحة؟',1),
  ('clinic_first_aid',4,'Y','Storage — Are medicines and consumables secured, labelled and stored within required environmental conditions?','التخزين — هل الأدوية والمستهلكات مؤمنة ومعنونة ومخزنة ضمن الظروف البيئية المطلوبة؟',1),
  ('clinic_first_aid',5,'Y','Utilities — Are lighting, power outlets, water supply and room cooling available without active fault?','الخدمات — هل الإنارة ومخارج الكهرباء وإمداد المياه وتبريد الغرفة متاحة دون عطل نشط؟',1),
  ('clinic_first_aid',6,'Y','Access and privacy — Are the room, door hardware, privacy provisions and access routes safe and functional?','الوصول والخصوصية — هل الغرفة وملحقات الأبواب وتجهيزات الخصوصية ومسارات الوصول آمنة وتعمل؟',2),
  ('server_data_room',1,'Y','Environment — Are temperature and humidity within the approved range with cooling operating normally?','البيئة — هل درجة الحرارة والرطوبة ضمن النطاق المعتمد والتبريد يعمل بصورة طبيعية؟',1),
  ('server_data_room',2,'Y','Power — Are UPS, PDUs and power feeds normal with no active alarm, overload or damaged connection?','الطاقة — هل UPS ووحدات توزيع الطاقة والمغذيات طبيعية دون إنذار أو تحميل زائد أو توصيل تالف؟',1),
  ('server_data_room',3,'Y','Alarms — Are environmental, fire and equipment monitoring systems free from unresolved active alarms?','الإنذارات — هل أنظمة مراقبة البيئة والحريق والمعدات خالية من إنذارات نشطة غير معالجة؟',1),
  ('server_data_room',4,'Y','Access control — Are doors, locks and access-control devices secure and is unauthorized storage absent?','التحكم بالدخول — هل الأبواب والأقفال وأجهزة التحكم بالدخول مؤمنة ولا يوجد تخزين غير مصرح به؟',1),
  ('server_data_room',5,'Y','Cabling — Are racks, patch leads and cable routes orderly, supported and clear of airflow or trip obstruction?','الكابلات — هل الرفوف وكابلات التوصيل ومسارات الكابلات مرتبة ومدعومة ولا تعيق تدفق الهواء أو تسبب التعثر؟',2),
  ('server_data_room',6,'Y','Water risk — Is the room free from active water ingress, condensation, leaking pipes and unprotected liquid sources?','مخاطر المياه — هل الغرفة خالية من تسرب المياه أو التكثف أو الأنابيب المتسربة أو مصادر السوائل غير المحمية؟',1),
  ('playground_outdoor',1,'Y','Play equipment — Are structures, fasteners, moving parts and protective barriers secure and free from dangerous damage?','معدات اللعب — هل الهياكل والمثبتات والأجزاء المتحركة والحواجز الواقية آمنة وخالية من التلف الخطير؟',1),
  ('playground_outdoor',2,'Y','Impact surface — Is safety surfacing continuous, correctly positioned and free from holes, lifting or hard exposed areas?','سطح الحماية — هل السطح الآمن متصل وفي موضعه الصحيح وخالٍ من الحفر أو الارتفاع أو المناطق الصلبة المكشوفة؟',1),
  ('playground_outdoor',3,'Y','Fencing and gates — Are perimeter fences and gates complete, secure and free from sharp edges or trapping points?','الأسوار والبوابات — هل الأسوار والبوابات المحيطة مكتملة ومؤمنة وخالية من الحواف الحادة أو نقاط الانحشار؟',2),
  ('playground_outdoor',4,'Y','Lighting — Are external lighting and associated covers secure, operational and free from exposed wiring?','الإنارة — هل الإنارة الخارجية وأغطيتها مثبتة وتعمل وخالية من الأسلاك المكشوفة؟',2),
  ('playground_outdoor',5,'Y','Ground condition — Are paths and activity areas free from holes, loose hazards, standing water and dangerous level changes?','حالة الأرض — هل الممرات ومناطق النشاط خالية من الحفر والمخاطر المفككة وتجمع المياه وفروق المناسيب الخطرة؟',1),
  ('playground_outdoor',6,'Y','Cleanliness — Is the area free from broken glass, sharp litter, animal waste and other hazardous contamination?','النظافة — هل المنطقة خالية من الزجاج المكسور والنفايات الحادة ومخلفات الحيوانات وأي تلوث خطر؟',1)
)
insert into public.checklist_library_template_items (
  library_template_id, item_index, default_answer,
  description_en, description_ar, sort_order, overdue_after_days, is_active
)
select t.id, s.item_index, s.default_answer,
       s.description_en, s.description_ar,
       s.item_index, s.overdue_days, true
from item_seed s
join public.checklist_library_templates t on t.slug = s.template_slug
on conflict (library_template_id, item_index) do update set
  default_answer = excluded.default_answer,
  description_en = excluded.description_en,
  description_ar = excluded.description_ar,
  sort_order = excluded.sort_order,
  overdue_after_days = excluded.overdue_after_days,
  is_active = true;
-- Reuse the mature seven-language worship content already maintained in the product.
insert into public.checklist_library_template_items (
  library_template_id, item_index, default_answer,
  description_en, description_ar, description_bn, description_hi,
  description_ml, description_tl, description_ta,
  sort_order, overdue_after_days, is_active
)
select lib.id, item.item_index, item.default_answer,
       item.description_en, item.description_ar, item.description_bn,
       item.description_hi, item.description_ml, item.description_tl,
       item.description_ta, item.sort_order, item.overdue_after_days, true
from public.checklist_library_templates lib
join public.checklist_templates source on (
  (lib.slug = 'prayer_hall' and source.code = 'AWQAF_MEN_PRAYER')
  or (lib.slug = 'washroom_hygiene_safety' and source.code = 'AWQAF_WUDU')
)
join public.checklist_template_items item on item.template_id = source.id
where item.is_active = true
on conflict (library_template_id, item_index) do update set
  default_answer = excluded.default_answer,
  description_en = excluded.description_en,
  description_ar = excluded.description_ar,
  description_bn = excluded.description_bn,
  description_hi = excluded.description_hi,
  description_ml = excluded.description_ml,
  description_tl = excluded.description_tl,
  description_ta = excluded.description_ta,
  sort_order = excluded.sort_order,
  overdue_after_days = excluded.overdue_after_days,
  is_active = true;
