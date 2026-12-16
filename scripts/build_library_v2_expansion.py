#!/usr/bin/env python3
import concurrent.futures as cf
import hashlib, json, os, pathlib, re, time, urllib.parse, urllib.request
from difflib import SequenceMatcher

ROOT = pathlib.Path(__file__).resolve().parents[1]
SPEC_PATH = ROOT / '.scratch/library_v2/catalog_spec.json'
OUT_DIR = ROOT / 'supabase/catalog'
OUT_DIR.mkdir(parents=True, exist_ok=True)
CATALOG_JSON = OUT_DIR / 'checklist_library_v2.json'
QA_JSON = OUT_DIR / 'checklist_library_v2_qa.json'
MIGRATION = ROOT / 'supabase/migrations/20261004110000_expand_checklist_library_v2.sql'
LANGS = ['en','ar','bn','hi','ml','tl','ta']
SCRIPT_RE = {
    'ar': re.compile(r'[\u0600-\u06ff]'),
    'bn': re.compile(r'[\u0980-\u09ff]'),
    'hi': re.compile(r'[\u0900-\u097f]'),
    'ml': re.compile(r'[\u0d00-\u0d7f]'),
    'ta': re.compile(r'[\u0b80-\u0bff]'),
}

CATEGORY_BASE = {
'education': [
('Are floors, stairs, walls and ceilings free from unsafe damage, loose finishes and trip hazards?',2),
('Is lighting adequate for the learning activity, with fittings secure and no failed or flickering lamps?',2),
('Is ventilation or HVAC operating normally, with occupied spaces free from abnormal heat, odor or active alarms?',2),
('Are doors, windows, handles and accessible glazing secure, serviceable and free from sharp or broken parts?',2),
('Are exits, escape routes, emergency lights and fire points visible, accessible and unobstructed?',1),
('Are circulation routes, ramps, stairs and handrails safe and usable by the intended occupants?',1),
('Is the area clean and orderly, with waste removed and no evidence of pests or hazardous contamination?',1),
('Are sockets, switches, visible cables and electrical fittings secure and free from overheating or exposed conductors?',1)],
'hygiene': [
('Are floors clean, slip-resistant where required, free from standing water and draining without blockage?',1),
('Are taps, water outlets, traps and visible plumbing serviceable and free from leakage or backflow signs?',1),
('Are sanitary and high-touch surfaces visibly clean and free from residue, mold or contamination?',1),
('Are required hygiene consumables available, correctly located and replenished for normal use?',1),
('Is ventilation effective and is the area free from persistent offensive odor or excessive humidity?',1),
('Are doors, partitions, locks and privacy fittings secure, clean and functional?',2),
('Are lights and electrical fittings suitable for the area, secure and free from visible damage or moisture risk?',1),
('Are waste containers suitable, covered where required, regularly cleared and free from pest evidence?',1)],
'workplace': [
('Are floors, walls, ceilings and finishes intact, clean and free from leaks, loose materials or trip hazards?',2),
('Is general and task lighting adequate, with no failed, flickering or exposed fittings?',2),
('Is temperature and ventilation comfortable, with air distribution operating without abnormal noise or active alarm?',2),
('Are sockets, floor boxes, plugs and extension leads secure, undamaged and free from unsafe overloading?',1),
('Are furniture, storage units and partitions stable, serviceable and free from sharp or loose parts?',2),
('Are doors, handles, closers, windows and glazing secure and operating correctly?',2),
('Are escape routes, exit doors, emergency lighting and fire equipment visible and unobstructed?',1),
('Are circulation areas orderly and free from loose cables, stored materials and other avoidable obstructions?',1)],
'worship': [
('Is the worship floor or carpet clean, dry, even and free from loose edges or trip hazards?',1),
('Is lighting adequate and are lamps, decorative fittings and accessible electrical parts secure and serviceable?',2),
('Is HVAC or ventilation operating normally and maintaining a comfortable, odor-free worship environment?',2),
('Is the public-address or prayer audio system secure and operating without abnormal noise or exposed cabling?',2),
('Are entrance doors, internal circulation and exit routes clear and suitable for the expected congregation flow?',1),
('Are emergency lights, fire points and exit signs visible, accessible and free from obstruction?',1),
('Are shoe-storage and transition areas orderly and arranged so they do not obstruct access or escape routes?',2),
('Are high-touch surfaces and shared facilities clean, maintained and free from visible contamination?',1)],
'hospitality': [
('Are floors, walls, ceilings and decorative finishes clean, intact and free from loose, sharp or unsafe damage?',2),
('Is lighting appropriate for guest use, with lamps, controls and decorative fittings secure and operational?',2),
('Is HVAC or ventilation operating normally, without abnormal noise, odor, condensation or active alarm?',2),
('Are guest-accessible sockets, switches, appliances and visible cords secure and free from damage or overheating?',1),
('Are doors, locks, handles, closers, windows and accessible glazing secure and functioning correctly?',1),
('Are escape routes, exit signs, emergency lighting and required fire equipment visible and unobstructed?',1),
('Is housekeeping satisfactory, with no visible dirt, waste accumulation, pests or avoidable clutter?',1),
('Are guest-facing fixtures, furniture and fittings stable, clean, functional and free from injury hazards?',2)],
'food_beverage': [
('Are food-contact and preparation surfaces smooth, clean, intact and free from contamination or damaged finishes?',1),
('Are handwashing facilities accessible, supplied and free from leakage or obstruction?',1),
('Are floor drains, sinks and drainage points clean, flowing freely and free from standing dirty water?',1),
('Is ventilation or extraction operating normally, with accessible hoods and grilles free from excessive grease buildup?',1),
('Are waste containers and pest-control conditions satisfactory, with no uncovered waste or pest evidence?',1),
('Are electrical, gas and appliance connections secure and free from visible damage, overheating or leakage signs?',1),
('Are cleaning chemicals labelled, closed and stored away from food, utensils and food-contact materials?',1),
('Are fire equipment, emergency isolation points and escape routes visible, accessible and unobstructed?',1)],
'healthcare': [
('Are floors, walls, ceilings and work surfaces intact, cleanable and free from visible contamination or water damage?',1),
('Are hand-hygiene facilities accessible, supplied and in serviceable condition?',1),
('Are general, clinical and sharps-waste arrangements segregated, labelled and free from overflow or leakage?',1),
('Is room ventilation or cooling operating normally, with no abnormal odor, condensation or active alarm?',1),
('Are required power, lighting and water services available and free from visible damage or leakage?',1),
('Are storage cabinets and shelves clean, secure, labelled where needed and arranged to prevent unsafe mixing?',1),
('Are access, privacy fittings and circulation routes safe, functional and appropriate for the intended users?',2),
('Are emergency routes, fire equipment and life-safety signs visible, accessible and unobstructed?',1)],
'laboratory': [
('Are benches, sinks and laboratory work surfaces intact, cleanable and free from cracks or hazardous damage?',1),
('Is room ventilation and any local exhaust or fume-control equipment operating without active fault or obstruction?',1),
('Is the emergency eyewash or safety shower accessible, unobstructed, visibly clean and ready for functional testing?',1),
('Are chemicals, samples and reagents labelled, closed and segregated according to their designated storage arrangements?',1),
('Are gas outlets, electrical fittings, hoses and visible service connections secure and free from damage or leakage signs?',1),
('Are laboratory waste containers suitable, labelled, correctly segregated and free from overflow or leakage?',1),
('Are hazard labels, emergency instructions and equipment identification legible and positioned where needed?',1),
('Are aisles, exits and emergency equipment clear, with benches and floors free from unnecessary clutter or spills?',1)],
'leisure': [
('Are floors, activity surfaces and circulation routes secure, clean and free from holes, lifting edges or trip hazards?',1),
('Is fixed or movable user equipment stable, complete and free from loose, broken or sharp components?',1),
('Is lighting adequate for the activity and are accessible fittings secure and operational?',2),
('Are barriers, handrails, gates and controlled-access points secure and suitable for the intended users?',1),
('Are exits and emergency circulation routes clearly usable and free from obstruction?',1),
('Are required fire and life-safety devices visible, accessible and in serviceable condition?',1),
('Is housekeeping satisfactory, with activity areas free from waste, spills and unsafe stored materials?',1),
('Are safety, capacity, directional or user-instruction signs present and legible where the activity requires them?',2)],
'technical': [
('Is access to the technical space controlled, clear and free from unauthorized storage or obstruction?',1),
('Are floors and working clearances clean, dry and free from loose materials, trip hazards and blocked access?',1),
('Is the area free from active water, oil, fuel or refrigerant leakage and from signs of damaging water ingress?',1),
('Is operating equipment free from abnormal noise, vibration, overheating, burning smell or active fault indication?',1),
('Are guards, covers, supports, anchors, insulation and accessible mechanical protection secure and complete?',1),
('Are gauges, indicators, local controls and alarm displays readable and free from unresolved abnormal indication?',1),
('Are lighting and ventilation adequate for safe inspection and maintenance activity?',2),
('Are emergency stops, isolation points, fire equipment and safety signs visible and accessible?',1)],
'storage': [
('Are racks, shelves and storage structures stable, anchored where required and free from impact or overload damage?',1),
('Are pedestrian and handling aisles clearly usable and free from stored goods, trip hazards and unsafe projections?',1),
('Are fire equipment, alarm points, sprinklers and exit routes visible and kept clear of stored materials?',1),
('Is lighting adequate throughout storage and access areas, with fittings secure and operational?',2),
('Are floors clean and dry, with spills, damaged packaging and loose waste promptly controlled?',1),
('Is the area free from water ingress, persistent dampness and visible pest activity?',1),
('Are materials labelled and segregated according to their designated storage compatibility and handling requirements?',1),
('Are doors, shutters, locks and controlled-access arrangements secure and functional?',2)],
'outdoor': [
('Are roads, paths, kerbs and paved surfaces even, stable and free from potholes or dangerous trip hazards?',1),
('Are drains, channels and grates clear, secure and free from standing water or obvious blockage?',1),
('Is external lighting operational and are poles, bollards and covers secure and free from exposed wiring?',1),
('Are fences, guardrails, gates and edge protection complete, stable and free from sharp or damaged sections?',1),
('Are traffic, safety and directional signs visible, legible and correctly positioned?',2),
('Are accessible routes, ramps and crossings clear and usable without obstruction?',1),
('Is the area free from hazardous litter, broken glass, loose debris and uncontrolled waste?',1),
('Are vegetation, loose materials and external objects controlled so they do not obstruct access, visibility or safety equipment?',2)],
'security': [
('Are controlled entrances, locks and security barriers secure, operational and free from visible damage?',1),
('Are primary and backup power arrangements for security equipment free from active fault indication?',1),
('Is lighting adequate for security operation, monitoring and safe access?',2),
('Are security communication devices available, connected and free from visible damage?',1),
('Are fire equipment, emergency routes and emergency contacts accessible within the security area?',1),
('Is ventilation or cooling adequate for occupied staff and installed security equipment?',2),
('Is the security work area orderly, with cables, records and equipment arranged without blocking access?',2),
('Are status displays, clocks, labels and identification information legible and current where applicable?',2)],
'retail_public': [
('Are public floors, walls, ceilings and finishes clean, intact and free from trip or falling-material hazards?',1),
('Is lighting adequate for customers and staff, with fittings secure and no failed or flickering lamps?',2),
('Is HVAC or ventilation operating normally, without abnormal heat, odor or active alarm?',2),
('Are entrances, accessible routes, doors and public circulation paths clear and safe to use?',1),
('Are counters, displays, furniture and public-facing fixtures stable and free from sharp or loose parts?',2),
('Are public-accessible sockets, leads and electrical equipment secure and free from damage or overloading?',1),
('Are exit routes, emergency signs and fire equipment visible, accessible and unobstructed?',1),
('Is housekeeping satisfactory, with waste controlled and public areas free from spills, clutter and pest evidence?',1)],
'environmental': [
('Are waste or recyclable materials contained so that leakage, windblown litter and uncontrolled release are prevented?',1),
('Are containers and storage positions clearly labelled and segregated for the intended waste or material stream?',1),
('Are floors and surrounding areas clean, with spilled material and residue removed promptly?',1),
('Are drains and nearby water pathways protected from contamination, blockage and uncontrolled discharge?',1),
('Is ventilation adequate and are persistent odor, heat or gas-accumulation concerns absent?',1),
('Is the area free from visible pest activity and conditions that could attract or shelter pests?',1),
('Is access controlled and are doors, gates or enclosures secure against unauthorized entry?',2),
('Are spill-response equipment, fire equipment and emergency instructions accessible where the stored material requires them?',1)],
'fire_life_safety': [
('Is the fire or life-safety equipment immediately accessible and free from stored materials or obstruction?',1),
('Is the equipment or route clearly identified with visible, legible signage and location marking?',1),
('Is the equipment, enclosure or door physically intact and free from obvious damage, corrosion or tampering?',1),
('Are status indicators, seals, gauges or local fault displays in their normal service condition where applicable?',1),
('Is the required operating or swing clearance free from furniture, stock and temporary obstructions?',1),
('Are protective covers, locks and anti-tamper arrangements intact without preventing emergency use?',1),
('Are service labels or inspection tags present and legible where provided by the maintenance regime?',2),
('Is access lighting adequate and is the approach route safe and unobstructed?',1)],
'transport': [
('Are accessible surfaces, doors, barriers and user-contact parts intact and free from sharp or loose components?',1),
('Are controls, indicators and displays legible, responsive and free from active fault indication?',1),
('Are approach routes and required clearances free from parked objects, stored materials and trip hazards?',1),
('Are emergency stop, alarm or communication features accessible and visibly serviceable?',1),
('Is lighting adequate around the equipment and user access area?',2),
('Are electrical enclosures, cables and connectors secure and free from overheating, exposed conductors or physical damage?',1),
('Are user instructions, warnings and identification signs present and legible?',2),
('Is the area clean, dry and free from debris, standing water and avoidable obstruction?',1)],
'residential': [
('Are floors, walls, ceilings and finishes intact, clean and free from active leaks or unsafe damage?',2),
('Is lighting adequate, with switches and fittings secure and operational?',2),
('Is HVAC or ventilation operating normally and free from abnormal noise, odor or condensation?',2),
('Are sockets, switches and visible electrical connections secure and free from damage or overheating?',1),
('Are water fixtures, traps and visible plumbing free from leakage, blockage and persistent dampness?',1),
('Are doors, locks, windows and accessible glazing secure and functioning correctly?',1),
('Are escape routes, emergency lighting and fire-safety provisions visible and unobstructed?',1),
('Is housekeeping satisfactory, with circulation areas free from waste, clutter and trip hazards?',1)],
}

SPECIFIC = {
'school_daily_facilities':['Are drinking-water points clean, accessible and free from leakage or damaged fittings?','Are classroom desks, chairs and shared teaching furniture stable and free from broken or sharp parts?','Are playground or assembly areas visible from safe access routes and free from obvious surface hazards?','Are school identification, room labels and safety notices legible and correctly positioned?'],
'classroom_learning_space':['Are desks and chairs arranged without blocking aisles, doors or teacher access?','Is the teaching board or display securely fixed, clean, undamaged and safely accessible?','Are teaching displays, shelves and wall-mounted items securely fixed and free from falling-object risk?','Are blinds, curtains and window controls secure and usable without loose cords or damaged hardware?'],
'school_science_lab':['Are chemical cabinets, reagent containers and teaching samples labelled, closed and arranged safely?','Are emergency eyewash, safety shower or equivalent emergency washing points accessible and ready for testing?','Are gas outlets, hoses and shut-off valves secure, identified and free from visible damage or leakage signs?','Are laboratory benches, sinks and experiment services arranged so emergency exits and teacher supervision remain clear?'],
'school_library':['Are bookshelves anchored or stable, not visibly overloaded and free from leaning or damaged sections?','Are reading tables and chairs stable and arranged with clear circulation between shelving rows?','Are books, media and returned materials stored without blocking sprinklers, lights, vents or exits?','Are computer stations and charging leads arranged without loose cables across public walking routes?'],
'nursery_daycare':['Are child-accessible sockets, gates, doors, corners and fittings protected against foreseeable injury?','Are toys and play equipment clean, intact and free from broken, loose or sharp parts?','Is the child-changing area cleanable, supplied and arranged to separate clean items from waste?','Are low-level furniture, cots or rest equipment stable and arranged with clear staff access and evacuation paths?'],
'washroom_hygiene_safety':['Are toilets, urinals and basins serviceable, securely fixed and free from blockage or leakage?','Are soap, tissue and hand-drying provisions available at the required user points?','Are mirrors, dispensers, grab rails and accessories secure and free from broken or sharp edges?','Are cubicle doors, locks and accessible sanitary provisions functional and usable?'],
'public_toilet_high_traffic':['Are toilet and basin surfaces visibly clean, dry and free from offensive odor between cleaning cycles?','Are soap, tissue, hand-drying supplies and waste bins replenished at each required point?','Are queue, entrance and circulation areas free from standing water and congestion hazards?','Are cleaning-status records or service indicators current and visible where the facility uses them?'],
'shower_changing_room':['Are shower heads, mixers and hoses secure, clean and free from leakage or damaged fittings?','Are benches, lockers, hooks and changing-room fixtures stable and free from broken or sharp parts?','Are wet-area floors and drains free from standing water, slime and blocked grates?','Are privacy screens, cubicles and changing partitions secure and functional?'],
'janitor_cleaning_room':['Are cleaning chemicals in approved, clearly labelled containers with closures secured?','Are incompatible chemicals segregated and stored away from personal items and public access?','Is the mop or service sink usable, draining freely and free from leakage or standing dirty water?','Are mops, machines, tools and carts stored securely without blocking the doorway, drains or emergency equipment?'],
'ablution_wudu_area':['Are ablution taps, seats and foot-washing points secure, clean and free from leakage?','Are floor gradients and drains controlling water without persistent ponding in user areas?','Are grab rails, steps and anti-slip provisions secure for wet use?','Are shoe transition and waiting areas arranged so they remain dry and do not obstruct worship circulation?'],
'office_area':['Are workstations and chairs stable, serviceable and arranged without obstructing circulation or exits?','Are floor boxes, data outlets and workstation cables managed without loose leads across walking routes?','Are storage cabinets and shelving stable, with heavy items stored without falling-object risk?','Are blinds, windows and glare-control features serviceable and safe to operate?'],
'meeting_conference_room':['Are conference tables, chairs and movable partitions stable and arranged with clear access to exits?','Are display screens, projectors, microphones and conferencing equipment securely mounted and functional?','Are floor boxes, presentation cables and adapters managed without creating trip hazards?','Are room-booking panels, controls and wayfinding signs legible and operational where provided?'],
'reception_waiting_area':['Are reception counters, queue barriers and waiting seats stable and arranged for safe public circulation?','Are accessible counter positions and wheelchair spaces unobstructed and usable?','Are visitor information, queue displays and directional signs legible and current?','Are public doors, entrance mats and weather-exposed thresholds secure and free from slip or trip hazards?'],
'records_archive_room':['Are archive shelves stable, labelled and arranged with safe access to stored records?','Are records stored clear of floors, walls, sprinklers and heat or moisture sources as required by the site arrangement?','Is the archive free from visible dampness, mold, pests and water-ingress evidence?','Are ladders or step stools serviceable and stored safely for retrieval from upper shelves?'],
'prayer_hall':['Are prayer carpets aligned, clean and free from loose seams, raised edges or wet areas?','Are Quran shelves, wall clocks and worship fittings securely fixed and accessible without obstructing circulation?','Is the imam or mihrab area free from damaged finishes, loose wiring and obstruction?','Are congregation entrances and accessible prayer positions arranged without narrowing emergency egress?'],
'mosque_support_spaces':['Are shoe racks, entrances and transition spaces orderly and free from blocked circulation?','Are storage rooms for worship supplies arranged without obstructing fire equipment or exits?','Are imam, administration or teaching rooms clean, serviceable and free from unsafe temporary wiring?','Are drinking-water and support-service points clean, functional and free from leakage?'],
'hotel_guest_room':['Is the bed correctly made with clean, dry, stain-free linen and no visible mattress or bedding damage?','Is the in-room safe securely fixed and able to open, lock and reset without fault indication?','Is the minibar or guest refrigerator clean, closing correctly and cooling without leakage or abnormal noise?','Do the guest television, remote control and room telephone perform their basic functions without visible damage?'],
'hotel_bathroom':['Are required guest bathroom amenities present, clean, sealed where applicable and arranged hygienically?','Are shower and bath sealants, grout and joints intact and free from mold, gaps or active seepage?','Are hot and cold water controls, shower fittings and basin fixtures secure and free from leakage?','Are mirrors, glass screens, towel rails and grab fittings secure and free from chips, cracks or sharp edges?'],
'hotel_corridor':['Is corridor carpet or flooring secure and free from lifted edges, tears, stains or trip hazards?','Are guest-room numbers and wayfinding signs present, legible and correctly positioned?','Are housekeeping trolleys and service items parked so they do not reduce corridor or fire-exit width?','Are decorative wall items, ceiling features and corridor furniture securely fixed and clear of evacuation routes?'],
'hotel_lobby':['Are lobby sofas, chairs, tables and decorative fixtures clean, stable and free from guest injury hazards?','Are entrance revolving, sliding or swing doors operating smoothly with safe sensors or hardware?','Are reception queue routes, luggage areas and accessible paths arranged without congestion or obstruction?','Are lobby information displays, clocks and directional signs current, legible and operational?'],
'hotel_housekeeping_room':['Are clean linen and used linen physically separated and protected from floor contamination?','Are housekeeping carts clean, orderly and arranged so chemicals are separated from guest supplies?','Are floor-pantry shelves labelled and stocked without unsafe overloading or blocked ventilation?','Is the service sink and associated drainage usable, clean and free from leakage or blockage?'],
'hotel_laundry':['Are washers, dryers and finishing machines operating without leakage, excessive vibration or damaged guards?','Are dryer lint filters and accessible lint-collection areas clean and free from excessive buildup?','Are soiled textiles, clean linen and finished items clearly separated to prevent cross-contamination?','Are steam, hot-surface and chemical handling areas protected, labelled and free from obvious leakage or unsafe access?'],
'banquet_function_hall':['Are banquet tables, chairs and movable partitions stable and arranged without blocking exits or aisles?','Are stage, dance-floor or raised-platform edges, steps and handrails secure and visible?','Are temporary AV, decorative and event power cables protected from public trip and damage risk?','Are occupancy layout, emergency signs and exit routes kept clear after event setup?'],
'hotel_spa_sauna':['Are spa or sauna benches, steps and handholds stable, clean and free from splinters, cracks or loose fixings?','Are sauna or steam-room controls, temperature display and emergency stop accessible and free from active fault?','Are wet-area floors, drains and poolside-style surfaces clean, slip-resistant and free from standing water?','Are treatment-room linens, reusable surfaces and shared guest-contact items stored and presented hygienically?'],
'pantry_kitchenette':['Are worktops, sinks and cabinets clean, intact and free from food residue or pest evidence?','Are refrigerators clean, closing correctly and maintaining the site-approved operating temperature range?','Are kettles, microwaves and small appliances intact and free from damaged cords or overheating signs?','Are food, beverages and disposable supplies stored cleanly and separated from chemicals and waste?'],
'commercial_kitchen':['Are cooking ranges, ovens, fryers and hot equipment stable, clean and free from visible fuel, oil or electrical defects?','Are grease filters, hood interiors and accessible extraction surfaces free from excessive grease buildup?','Are raw, ready-to-eat and allergen-sensitive preparation zones separated according to the approved kitchen arrangement?','Are cold and hot holding equipment displays within the approved operating range and free from active fault indication?'],
'restaurant_dining_area':['Are dining tables, chairs and high chairs stable, clean and free from sharp, loose or damaged parts?','Are service stations and condiment areas clean, orderly and protected from contamination?','Are customer aisles and accessible seating positions clear after table setup?','Are decorative fixtures, menu displays and suspended items securely fixed and safe above occupied areas?'],
'cold_room_freezer':['Is the room temperature display within the approved operating range and free from active alarm?','Are doors, gaskets, handles and emergency release mechanisms intact and functioning?','Are evaporator units and condensate drains free from excessive ice, blockage or leakage?','Are stored foods raised, labelled and arranged to allow airflow without overloading shelves or blocking evaporators?'],
'dry_food_store':['Are dry foods sealed, labelled and stored off the floor in clean, dry designated locations?','Are shelves stable and arranged so stock does not obstruct ventilation, lights, sprinklers or inspection access?','Is stock rotation visually controlled, with damaged or leaking packages separated from usable stock?','Is the room free from moisture, pests, strong odors and chemical storage?'],
'dishwashing_area':['Are pre-rinse, wash and rinse sinks or machines clean, functional and free from leakage?','Are clean utensils physically separated from dirty-return items and splash contamination?','Are racks, drainboards and drying areas clean, stable and arranged for hygienic air drying?','Are chemical dosing containers labelled, connected securely and protected from accidental mixing or contact?'],
'clinic_first_aid':['Are first-aid supplies present, organized and within visible expiry dates where dates are provided?','Is emergency-response equipment complete, accessible and ready for use without active fault indication?','Are clinical surfaces, handwashing points and waste arrangements clean and serviceable?','Are room access, privacy provisions and patient circulation clear and safe?'],
'treatment_examination_room':['Is the examination couch or treatment chair stable, cleanable and free from torn upholstery or loose components?','Are examination lights, wall services and equipment connections secure and functional?','Are clean supplies protected from used items, waste and splash contamination?','Are curtains, screens and door privacy controls clean, intact and usable?'],
'health_waiting_reception':['Are waiting seats stable, clean and arranged to maintain accessible circulation and emergency egress?','Are reception counters and privacy screens secure, clean and usable by the intended visitors?','Are queue, call or information displays legible and functioning where provided?','Are drinking-water, child, wheelchair or other designated waiting provisions clean and unobstructed where provided?'],
'pharmacy_store':['Are medicine shelves and cabinets clean, labelled, stable and arranged without overloading?','Are refrigerator or controlled-storage displays within the approved range and free from active alarm where used?','Are restricted or high-control storage cabinets secured according to the site access arrangement?','Is stock protected from direct heat, water ingress, pests and inappropriate chemical storage?'],
'dental_clinic_room':['Is the dental chair stable, intact and free from visible leakage or damaged upholstery?','Are dental-unit water, suction and visible service hoses secure and free from obvious leaks or damage?','Are clean and used instrument flows physically separated according to the room arrangement?','Are sharps containers and clinical waste points accessible, correctly positioned and free from overfill?'],
'medical_waste_room':['Are infectious, sharps and other healthcare waste streams clearly labelled and physically segregated?','Are waste containers closed, intact, leak-free and not overfilled?','Is the room access-controlled, washable and free from loose waste, spills and pest activity?','Are hand hygiene, spill-response materials and cleaning provisions available for the waste-handling area?'],
'general_laboratory':['Are balances, analyzers and bench equipment stable, clean and free from damaged cords or active fault indication?','Are samples and reagents stored in designated labelled locations without blocking ventilation or emergency access?','Are refrigerators or incubators free from active alarm and within the approved operating range where applicable?','Are glassware and reusable equipment stored safely without cracked, broken or unstable stacking?'],
'chemical_laboratory':['Are flammable, corrosive and incompatible chemicals segregated in designated cabinets or storage zones?','Are fume cupboards visibly unobstructed and free from active airflow alarm where fitted?','Are spill kits and chemical emergency information accessible near the relevant work area?','Are reagent bottles capped, labelled and free from crystallization, leakage or damaged containers?'],
'sample_collection_room':['Is the collection chair or couch stable, cleanable and free from torn or loose components?','Are clean collection supplies protected from used materials and clinical waste?','Are sharps containers accessible, secure and below the marked fill limit?','Are specimen-labeling, hand-hygiene and temporary sample-holding areas clean and orderly?'],
'swimming_pool':['Is pool water visibly clear and are displayed disinfectant and pH readings within the approved operating range?','Are rescue rings, reaching poles, depth markings and required safety signs present and accessible?','Is the pool deck clean, slip-resistant and free from standing water, broken tiles or trip hazards?','Are circulation pumps, filters, valves and visible pipework operating without abnormal vibration or leakage?'],
'theatre_auditorium':['Are fixed seats, rows, accessible positions and seat fixings stable and free from sharp damage?','Are stage edges, stairs, handrails, curtains and accessible backstage routes safe and secure?','Are microphones, speakers, displays, control racks and AV cabling free from active fault or unsafe loose leads?','Are aisles, illuminated exit signs and audience escape routes kept clear throughout the seating layout?'],
'gym_fitness':['Are exercise machines, benches and free-weight equipment stable and free from damaged cables, pins or guards?','Are sports flooring and mat edges secure, dry and free from lifting or torn sections?','Are shared equipment, drinking points and high-touch surfaces clean and maintained?','Are free weights and accessories returned to stable racks without obstructing circulation?'],
'playground_outdoor':['Are play structures, fasteners, moving parts and protective barriers secure and free from dangerous damage?','Is impact-attenuating surfacing continuous and free from holes, lifting or hard exposed areas?','Are perimeter fences and gates complete and free from sharp edges, trapping points or uncontrolled openings?','Is the play area free from broken glass, animal waste and other hazardous contamination?'],
'indoor_sports_hall':['Are court surfaces, line markings and floor joints intact, dry and free from raised edges or damage?','Are goals, hoops, nets, wall pads and retractable sports equipment securely fixed and serviceable?','Are bleachers or spectator seats stable, correctly deployed and clear of unsafe gaps or loose parts?','Are sports stores arranged so balls, mats and equipment cannot fall into exits or circulation routes?'],
'mechanical_plant_room':['Are pumps, valves, strainers, joints and equipment bases free from water, oil or refrigerant leakage?','Are pumps, fans and motors operating without abnormal noise, vibration, heat or smell?','Are coupling guards, belts, supports, anchors and insulation secure and complete?','Are gauges, sensors and local control panels readable and free from active abnormal alarm?'],
'electrical_room':['Are switchboards and distribution panels closed, secured, labelled and free from active trip or alarm?','Are panels, breakers, cables and terminations free from visible overheating, burn marks or damage?','Are statutory working clearances and panel-access zones free from storage and obstruction?','Is the room free from roof, pipe, wall or floor water ingress and condensation risk?'],
'server_data_room':['Are temperature and humidity displays within the approved operating range and cooling free from active fault?','Are UPS, PDUs and power feeds free from active alarm, overload indication or damaged connections?','Are racks, patch leads and cable routes orderly, supported and clear of airflow obstruction?','Is the room free from active water ingress, condensation, leaking pipework and unprotected liquid sources?'],
'ahu_fan_room':['Are AHU access panels, filters and service doors secured and free from damaged seals?','Are fan and motor assemblies free from abnormal vibration, belt damage, overheating or unusual noise?','Are drain pans and condensate lines clean, draining and free from overflow or standing water?','Are filter differential indicators or local status displays readable and within the site-approved operating condition?'],
'chiller_plant':['Are chillers free from active refrigerant, oil or water leakage and unresolved fault indication?','Are chilled-water and condenser-water pumps, valves and strainers free from abnormal vibration or leakage?','Are operating temperatures, pressures and flow indications within the site-approved range without unstable readings?','Are refrigerant safety, ventilation and emergency isolation provisions accessible and free from obstruction?'],
'pump_room':['Are duty and standby pumps free from abnormal vibration, overheating, seal leakage or unusual noise?','Are suction and discharge valves, gauges, flexible connectors and supports secure and serviceable?','Are sumps, drains and floor channels free from overflow, blockage and standing contaminated water?','Are automatic controls, pressure switches and local status indicators free from active abnormal alarm?'],
'generator_room':['Is the generator free from active fuel, oil or coolant leakage and unresolved alarm indication?','Are fuel lines, day tank, caps and containment arrangements secure and free from seepage?','Are batteries, chargers and starting-system connections secure and free from corrosion or damage?','Are exhaust components, guards and hot-surface protection secure and free from visible leakage or obstruction?'],
'ups_battery_room':['Are UPS modules free from active fault, overload or bypass indication outside the approved operating state?','Are battery cabinets or racks secure and batteries free from swelling, leakage, corrosion or damaged terminals?','Is room cooling and ventilation operating normally without excessive heat or blocked air paths?','Are DC isolation, warning labels and battery safety provisions accessible and legible?'],
'warehouse_storage':['Are racks upright, anchored and free from impact damage, deformation or missing safety components?','Are goods stacked stably within designated locations and clear of sprinklers, lights and exits?','Are load signs, rack labels and aisle markings present and legible where provided?','Are damaged pallets, unstable loads and leaking packages isolated from normal storage?'],
'loading_dock':['Are dock edges, bumpers, levellers and dock plates intact, secure and free from unsafe gaps?','Are vehicle restraints, wheel stops or loading controls serviceable where provided?','Are pedestrian routes, guardrails and crossing points separated from vehicle movement and kept clear?','Is the dock surface free from spills, loose packaging and standing water that could cause slips?'],
'receiving_dispatch':['Are incoming and outgoing goods physically separated and clearly identified to avoid mix-up?','Are staging lanes, pallet positions and pedestrian routes marked and free from congestion?','Are scales, scanners or receiving equipment secure and free from damaged cables or active fault?','Are damaged, rejected or quarantine items isolated from released stock in designated areas?'],
'chemical_store':['Are chemical containers closed, legible and free from leakage, bulging or physical damage?','Are incompatible chemicals physically segregated according to the approved storage arrangement?','Is spill containment intact and are spill-response materials accessible near the storage area?','Are ventilation, emergency washing and fire provisions accessible and free from obstruction where required?'],
'parking_car_park':['Are parking bay markings, accessible bays and traffic arrows visible and usable?','Are wheel stops, bollards, barriers and height-control devices secure and free from impact damage?','Are ramps, speed-control features and pedestrian crossings free from potholes, oil spills and loose debris?','Are ventilation or carbon-monoxide monitoring systems free from active alarm where enclosed parking uses them?'],
'external_road_walkway':['Are pedestrian crossings, kerbs and tactile or accessible transition points intact and unobstructed?','Are road markings, directional arrows and traffic signs visible and legible?','Are speed humps, bollards and vehicle-control features secure and free from impact damage?','Are utility covers and gratings flush, secure and free from broken or missing sections?'],
'landscape_irrigation':['Are irrigation heads, valves and visible pipework operating without uncontrolled leakage or overspray onto walkways?','Are trees, branches and planting controlled so they do not obstruct lights, signs, cameras or pedestrian clearance?','Are planters, edging and retaining features stable and free from sharp or loose components?','Is landscape drainage preventing prolonged ponding, soil washout and slippery algae on adjacent paths?'],
'roof_area':['Are roof access doors, hatches, ladders and edge-protection systems secure and unobstructed?','Are roof membranes and flashings free from visible punctures, open seams and standing water around penetrations?','Are drains, scuppers and gutters clear of debris and able to receive runoff?','Are rooftop equipment bases, pipe supports and loose materials secured against movement and wind hazard?'],
'stormwater_drainage':['Are catch basins, channels and grates clear of silt, litter and vegetation blockage?','Are drain covers secure, intact and safe for the surrounding pedestrian or vehicle load?','Are visible outfalls and flow paths free from obstruction, erosion and uncontrolled discharge evidence?','Are low points free from persistent ponding after normal drainage opportunity?'],
'security_guard_room':['Are guard desks, chairs, key cabinets and visitor-control equipment secure and orderly?','Are radios, telephones, panic buttons and security communication devices available and functioning?','Are keys, passes and access cards stored in controlled, clearly identified locations?','Are visitor logs, emergency contacts and escalation information accessible to the guard team?'],
'cctv_control_room':['Are CCTV monitors and video-wall displays clear, powered and free from unresolved fault indication?','Are recording, network and storage equipment racks orderly, cooled and free from active alarm?','Are camera labels, screen layouts and time displays legible and consistent enough for operators to identify locations?','Are operator workstations and cabling arranged without blocking ventilation, access or emergency routes?'],
'access_control_doors':['Do controlled doors close and latch reliably without dragging, slamming or remaining unsecured?','Are card readers, request-to-exit devices and door-status indicators secure and responsive?','Are magnetic locks, electric strikes and visible wiring protected from damage or tampering?','Do emergency release and fail-safe provisions remain accessible and clearly identified where fitted?'],
'retail_shop':['Are merchandise displays and shelves stable and arranged without overhang or falling-object hazards?','Are checkout counters, queue barriers and customer fixtures stable and accessible?','Are stock and promotional displays kept clear of exits, fire equipment and required aisles?','Are back-of-house doors and stock interfaces arranged so goods handling does not create public trip hazards?'],
'mall_common_area':['Are escalator or lift approaches, atrium edges and public barriers kept clear and secure?','Are public seating, planters and kiosks stable and arranged without narrowing emergency routes?','Are wayfinding, floor-directory and emergency information displays legible and current?','Are spill-prone food or entrance areas monitored so wet floors are promptly controlled and signed?'],
'public_service_counter':['Are service counters, screens and transaction openings stable, clean and free from sharp damage?','Are queue systems, barriers and ticketing displays functioning and arranged for accessible circulation?','Are accessible service positions unobstructed and usable by wheelchair users?','Are privacy, document-handling and public information areas arranged without exposing loose cables or unsafe equipment?'],
'waste_room_general':['Are waste bins or compactors intact, closed where required and free from leakage or overflow?','Are general waste streams separated from hazardous, clinical, chemical and recyclable materials?','Are floors, walls and drains washable, clean and free from persistent leachate or residue?','Are doors, ventilation and pest-proofing arrangements functional and free from uncontrolled odor or access?'],
'recycling_area':['Are recycling streams clearly labelled and containers matched to the intended material type?','Are cardboard, plastics, metals and other recyclables stored without unstable piles or blocked access?','Are contaminated or non-recyclable materials separated from clean recycling streams?','Are balers or compacting equipment guarded, isolated and free from active fault where provided?'],
'pest_control_monitoring':['Are monitoring stations present at their designated locations, intact and identifiable?','Are bait boxes or traps secured against accidental movement and unauthorized access?','Is there no visible pest activity, droppings, gnawing, nesting material or insect buildup around the monitored area?','Are gaps, standing water, food residue and waste conditions that could support pests controlled around the location?'],
'fire_exit_route':['Are exit doors and escape routes immediately usable without keys, chains or stored obstruction where required?','Are exit signs and directional arrows illuminated or clearly visible along the escape path?','Are stairs, handrails, landings and corridor surfaces free from damage and trip hazards?','Are final exits able to open fully to a safe discharge area without external blockage?'],
'fire_door_inspection':['Does the fire door close fully into the frame from an open position without being wedged or obstructed?','Are door leaf, frame, hinges, closer and latch intact and securely fixed?','Are smoke or intumescent seals continuous and free from obvious missing or damaged sections where fitted?','Are glazing panels, vision panels and fire-door identification labels intact and legible where provided?'],
'fire_alarm_control_panel':['Does the fire alarm panel show its normal condition without unresolved fire, fault, disablement or supervisory indication?','Are panel controls, zone labels and system identification legible and protected from unauthorized operation?','Is access to the panel clear and is the surrounding area free from storage or water-ingress risk?','Are required logbook, zone chart or emergency contact references available near the panel where provided?'],
'lift_elevator':['Do lift doors open and close smoothly without striking, dragging or leaving unsafe gaps?','Are car and landing buttons, displays, indicators and accessibility features secure and responsive?','Is the lift car floor level with the landing within normal service condition and free from trip edges?','Are alarm, emergency communication and emergency lighting features available and free from visible fault indication?'],
'ev_charging_area':['Are charging units securely mounted and free from impact damage, cracked housings or exposed live parts?','Are charging cables and connectors intact, stored safely and free from cuts, crushing or trip hazards?','Are bollards, bay markings and vehicle-clearance zones arranged to protect chargers from impact?','Are charger displays, status lights and isolation or emergency-stop features legible and free from active fault?'],
'residential_common_area':['Are corridor, lobby and stair finishes clean, intact and free from loose tiles, damaged ceilings or trip hazards?','Are apartment wayfinding, floor numbers and emergency signs legible and correctly positioned?','Are mailboxes, shared furniture and common-area fixtures secure and free from sharp damage?','Are refuse, delivery and temporary stored items kept clear of residential escape routes?'],
'apartment_turnover':['Are all rooms free from construction debris, stains, damage and incomplete finishing before handover?','Do all doors, locks, windows, cabinets and drawers open, close and latch correctly?','Are installed lights, sockets, switches, HVAC controls and fixed appliances functional without visible defect?','Are bathroom and kitchen fixtures leak-free, clean and ready for normal occupant use?'],
'residential_kitchen':['Are cabinets, worktops and sink units secure, clean and free from swelling, cracks or sharp damage?','Are cooktop, hood and fixed kitchen appliances secure and free from damaged controls or power connections?','Are water supply, sink trap and drainage connections free from leakage and blockage?','Are refrigerator, oven and appliance ventilation clearances unobstructed where appliances are installed?'],
'residential_bathroom':['Are toilet, basin, shower and bath fixtures secure, clean and free from leakage or blockage?','Are waterproof joints, grout and sealant free from open gaps, mold and active seepage?','Are wet-area floor falls and drains controlling water without persistent ponding?','Are mirrors, screens, grab rails and accessories securely fixed and free from broken or sharp edges?'],
}

STARTER_SLUGS = {
'school_daily_facilities','classroom_learning_space','washroom_hygiene_safety','public_toilet_high_traffic','office_area','meeting_conference_room','reception_waiting_area','prayer_hall','pantry_kitchenette','hotel_guest_room','hotel_bathroom','restaurant_dining_area','clinic_first_aid','general_laboratory','gym_fitness','parking_car_park','residential_common_area','residential_kitchen','residential_bathroom','fire_exit_route'
}
EXISTING_SLUGS = {'school_daily_facilities','washroom_hygiene_safety','pantry_kitchenette','office_area','prayer_hall','swimming_pool','theatre_auditorium','mechanical_plant_room','electrical_room','warehouse_storage','gym_fitness','clinic_first_aid','server_data_room','playground_outdoor'}


def translate(text, target, source='en', timeout=20):
    url = 'https://translate.googleapis.com/translate_a/single?client=gtx&sl=%s&tl=%s&dt=t&q=%s' % (source,target,urllib.parse.quote(text))
    req = urllib.request.Request(url, headers={'User-Agent':'Mozilla/5.0'})
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=timeout) as r:
                data = json.load(r)
            return ''.join(x[0] for x in data[0]).strip()
        except Exception:
            if attempt == 4: raise
            time.sleep(0.5 * (attempt + 1))


def translate_lines(lines, target, source='en'):
    joined = '\n'.join(x.replace('\n',' ').strip() for x in lines)
    out = translate(joined, target, source=source)
    parts = [x.strip() for x in out.splitlines() if x.strip()]
    if len(parts) == len(lines): return parts
    # Fallback if the provider merged lines.
    return [translate(x, target, source=source) for x in lines]


def norm_words(s):
    return [w for w in re.findall(r'[a-z0-9]+', s.lower()) if len(w) > 2 and w not in {'the','and','are','with','from','into','for','without','where','that','this'}]


def semantic_score(src, back):
    a=' '.join(norm_words(src)); b=' '.join(norm_words(back))
    if not a or not b: return 0.0
    return SequenceMatcher(None,a,b).ratio()


def q(s): return s.replace("'", "''")
def arr(values): return "array[" + ','.join("'%s'" % q(v) for v in values) + "]::text[]"

def product_id(slug):
    h=hashlib.sha1(slug.encode()).hexdigest()[:6]
    return ('checklib_' + slug[:24] + '_' + h)[:40]


def validate_catalog(rows):
    spec=json.loads(SPEC_PATH.read_text())['templates']
    assert len(rows)==len(spec)==79
    byslug={r['slug']:r for r in rows}
    assert len(byslug)==79
    for s in spec:
        r=byslug[s['slug']]
        assert len(r['items'])==12, s['slug']
        ens=[]
        for n,it in enumerate(r['items'],1):
            assert it['item_index']==n
            for lang in LANGS:
                val=it['description_'+lang]
                assert isinstance(val,str) and len(val.strip())>=8, (s['slug'],n,lang)
                if lang in SCRIPT_RE: assert SCRIPT_RE[lang].search(val), (s['slug'],n,lang,val)
            ens.append(re.sub(r'\W+',' ',it['description_en'].lower()).strip())
        assert len(set(ens))==12, s['slug']
    return True


def build():
    spec=json.loads(SPEC_PATH.read_text())
    assert set(x['category_slug'] for x in spec['templates']) <= set(CATEGORY_BASE)
    assert set(x['slug'] for x in spec['templates']) == set(SPECIFIC)
    rows=[]
    for t in spec['templates']:
        raw=CATEGORY_BASE[t['category_slug']] + [(x,1 if any(k in x.lower() for k in ['emergency','fire','leak','alarm','chemical','sharps','guard','exit','safety','secure']) else 2) for x in SPECIFIC[t['slug']]]
        assert len(raw)==12
        desc_en=f"Professional field inspection for {t['name_en']}, covering condition, safety, hygiene, operation and risks specific to this facility."
        tags=sorted(set([t['category_slug'],t['slug'].replace('_',' ')] + [w.lower() for w in re.findall(r'[A-Za-z]{4,}',t['name_en'])]))[:8]
        rows.append({**t,'description_en':desc_en,'facility_tags':tags,'items_en':raw})

    # Translate per template in parallel: 7 languages total, English is source.
    def localize(row):
        texts=[x[0] for x in row['items_en']]
        trans={'en':texts}
        desc={'en':row['description_en']}
        for lang in LANGS[1:]:
            trans[lang]=translate_lines(texts,lang)
            desc[lang]=translate(row['description_en'],lang)
        items=[]
        for i,(en,days) in enumerate(row['items_en'],1):
            items.append({'item_index':i,'default_answer':'Y','overdue_days':days,**{'description_'+lang:trans[lang][i-1] for lang in LANGS}})
        return {k:v for k,v in row.items() if k!='items_en'} | {'description_ar':desc['ar'],'items':items}

    localized=[]
    with cf.ThreadPoolExecutor(max_workers=10) as ex:
        futures={ex.submit(localize,r):r['slug'] for r in rows}
        for n,f in enumerate(cf.as_completed(futures),1):
            localized.append(f.result()); print(f'localized {n}/79 {futures[f]}',flush=True)
    order={x['slug']:i for i,x in enumerate(spec['templates'])}
    localized.sort(key=lambda r:order[r['slug']])
    validate_catalog(localized)

    # Static multilingual integrity is the release gate. Back-translation is
    # optional because public translation endpoints can rate-limit a second pass.
    static_qa = {
        'qa_type': 'static_multilingual_integrity',
        'templates': len(localized),
        'categories': len(spec['categories']),
        'items': sum(len(x['items']) for x in localized),
        'localized_item_strings': sum(len(x['items']) * len(LANGS) for x in localized),
        'languages': LANGS,
        'errors': [],
    }
    QA_JSON.write_text(json.dumps(static_qa, ensure_ascii=False, indent=2))

    if os.environ.get('LIBRARY_BACKTRANSLATION_QA') == '1':
        qa=[]
        def qa_one(row,lang):
            src=[x['description_en'] for x in row['items']]
            tgt=[x['description_'+lang] for x in row['items']]
            back=translate_lines(tgt,'en',source=lang) if lang!='en' else src
            scores=[semantic_score(a,b) for a,b in zip(src,back)]
            return {'slug':row['slug'],'language':lang,'min_score':round(min(scores),3),'avg_score':round(sum(scores)/len(scores),3),'low_items':[i+1 for i,s in enumerate(scores) if s<0.32]}
        with cf.ThreadPoolExecutor(max_workers=4) as ex:
            futures=[ex.submit(qa_one,r,l) for r in localized for l in LANGS[1:]]
            for f in cf.as_completed(futures): qa.append(f.result())
        back_path = OUT_DIR / 'checklist_library_v2_backtranslation_qa.json'
        back_path.write_text(json.dumps(sorted(qa,key=lambda x:(x['slug'],x['language'])),ensure_ascii=False,indent=2))

    CATALOG_JSON.write_text(json.dumps(localized,ensure_ascii=False,indent=2))
    emit_sql(spec,localized)
    print('DONE categories',len(spec['categories']),'templates',len(localized),'items',sum(len(x['items']) for x in localized),'translations',sum(len(x['items'])*7 for x in localized))


def emit_sql(spec,rows):
    lines=["-- Checklist Library V2: 79 professional facility-specific checklists, seven languages.","-- Generated by scripts/build_library_v2_expansion.py; edit the generator/catalog, not this migration by hand.","", "-- Preserve every currently published revision before replacing live catalog content.","select public.snapshot_checklist_library_revision(id, version_number) from public.checklist_library_templates where is_published;",""]
    # Categories
    vals=[]
    for i,c in enumerate(spec['categories'],1): vals.append("('%s','%s','%s','%s',%d)"%(q(c['slug']),q(c['name_en']),q(c['name_ar']),q(c['icon_key']),i*10))
    lines += ["insert into public.checklist_library_categories(slug,name_en,name_ar,icon_key,sort_order) values",',\n'.join(vals),"on conflict(slug) do update set name_en=excluded.name_en,name_ar=excluded.name_ar,icon_key=excluded.icon_key,sort_order=excluded.sort_order,is_active=true;",""]
    # Insert missing templates unpublished. Existing commercial entitlement fields are preserved.
    vals=[]
    for i,r in enumerate(rows,1):
        starter=r['slug'] in STARTER_SLUGS; access='starter_included' if starter else 'premium'; pid='null' if starter else "'%s'"%product_id(r['slug']); price='null' if starter else str(2900 if r['category_slug'] in {'hygiene','workplace','outdoor','residential','retail_public'} else 3900 if r['category_slug'] not in {'technical','laboratory'} else 4900)
        vals.append("((select id from public.checklist_library_categories where slug='%s'),'%s',1,'%s','%s','%s','%s',%s,%s,'%s','starter',%s,%s,'QAR',false,%d)"%(q(r['category_slug']),q(r['slug']),q(r['name_en']),q(r['name_ar']),q(r['description_en']),q(r['description_ar']),arr(r['facility_tags']),arr(LANGS),access,pid,price,i*10))
    lines += ["insert into public.checklist_library_templates(category_id,slug,version_number,name_en,name_ar,description_en,description_ar,facility_tags,languages,access_model,minimum_plan_tier,google_play_product_id,list_price_minor,list_price_currency,is_published,sort_order) values",',\n'.join(vals),"on conflict(slug) do nothing;",""]
    # Update metadata without changing entitlement for existing products.
    for i,r in enumerate(rows,1):
        starter=r['slug'] in STARTER_SLUGS; access='starter_included' if starter else 'premium'; pid='null' if starter else "'%s'"%product_id(r['slug']); price='null' if starter else str(2900 if r['category_slug'] in {'hygiene','workplace','outdoor','residential','retail_public'} else 3900 if r['category_slug'] not in {'technical','laboratory'} else 4900)
        lines.append("update public.checklist_library_templates set category_id=(select id from public.checklist_library_categories where slug='%s'),name_en='%s',name_ar='%s',description_en='%s',description_ar='%s',facility_tags=%s,sort_order=%d,access_model=case when slug in (%s) then access_model else '%s' end,google_play_product_id=case when google_play_product_id is not null then google_play_product_id else %s end,list_price_minor=case when list_price_minor is not null then list_price_minor else %s end where slug='%s';"%(q(r['category_slug']),q(r['name_en']),q(r['name_ar']),q(r['description_en']),q(r['description_ar']),arr(r['facility_tags']),i*10,','.join("'%s'"%q(x) for x in EXISTING_SLUGS),access,pid,price,q(r['slug'])))
    lines.append("")
    # Replace live item payload.
    lines.append("delete from public.checklist_library_template_items where library_template_id in (select id from public.checklist_library_templates where slug in (%s));" % ','.join("'%s'"%q(r['slug']) for r in rows))
    vals=[]
    for r in rows:
        for it in r['items']:
            vals.append("((select id from public.checklist_library_templates where slug='%s'),%d,'%s','%s','%s','%s','%s','%s','%s','%s',%d,%d,true)"%(q(r['slug']),it['item_index'],it['default_answer'],q(it['description_en']),q(it['description_ar']),q(it['description_bn']),q(it['description_hi']),q(it['description_ml']),q(it['description_tl']),q(it['description_ta']),it['item_index'],it['overdue_days']))
    lines += ["insert into public.checklist_library_template_items(library_template_id,item_index,default_answer,description_en,description_ar,description_bn,description_hi,description_ml,description_tl,description_ta,sort_order,overdue_after_days,is_active) values",',\n'.join(vals),";",""]
    # Existing V1 -> V2; newly inserted remain V1. Publish only after all content exists.
    existing=','.join("'%s'"%q(x) for x in EXISTING_SLUGS)
    lines.append("update public.checklist_library_templates set languages=%s, version_number=case when slug in (%s) then greatest(version_number+1,2) else greatest(version_number,1) end, is_published=true, published_at=now() where slug in (%s);"%(arr(LANGS),existing,','.join("'%s'"%q(r['slug']) for r in rows)))
    lines.append("")
    lines.append("do $$ declare r record; begin for r in select id,slug from public.checklist_library_templates where is_published loop if not public.checklist_library_content_is_publishable(r.id) then raise exception 'Library V2 quality gate failed for %',r.slug; end if; end loop; end $$;")
    MIGRATION.write_text('\n'.join(lines))

if __name__=='__main__': build()
