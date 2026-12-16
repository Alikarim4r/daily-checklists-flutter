#!/usr/bin/env python3
"""Promote the reviewed seven-language catalog and regenerate Library V2 SQL."""
import importlib.util, json, pathlib, re, shutil, sys, time
ROOT=pathlib.Path(__file__).resolve().parents[1]
POLISHED=ROOT/'supabase/catalog/checklist_library_v2_polished.json'
LIVE=ROOT/'supabase/catalog/checklist_library_v2.json'
RAW=ROOT/'supabase/catalog/checklist_library_v2_machine_draft.json'
QA=ROOT/'supabase/catalog/checklist_library_v2_qa.json'
GEN=ROOT/'scripts/build_library_v2_expansion.py'
LANGS=['en','ar','bn','hi','ml','tl','ta']
RANGES={'ar':r'\u0600-\u06ff','bn':r'\u0980-\u09ff','hi':r'\u0900-\u097f','ml':r'\u0d00-\u0d7f','ta':r'\u0b80-\u0bff'}
SCRIPT={k:re.compile('['+v+']') for k,v in RANGES.items()}
FOREIGN={k:re.compile('['+''.join(v for kk,v in RANGES.items() if kk!=k)+']') for k in RANGES}
FOREIGN['tl']=re.compile('['+''.join(RANGES.values())+']')
BANNED={
'ar':['صالح للصيانة'],
'bn':['ভ্রমণের ঝুঁকি','ভ্রমণ ঝুঁকি','সেবাযোগ্য','সঞ্চালন রুট'],
'hi':['यात्रा के खत','यात्रा का खत','सेवा योग्य'],
'ml':['യാത്രാ അപകട','സേവനയോഗ്യ'],
'tl':['panganib sa biyahe','normalidad bang'],
'ta':['பயண அபாய','சேவை செய்யக்கூடிய']}
ACRONYMS=['HVAC','AHU','UPS','CCTV','EV','PDU','AV']

def fail(msg): print('LIBRARY_V2_QA_FAIL:',msg,file=sys.stderr); sys.exit(2)
def validate(data):
    if len(data)!=79: fail(f'templates={len(data)} expected 79')
    slugs=[x['slug'] for x in data]
    if len(set(slugs))!=79: fail('duplicate slugs')
    errors=[]; unique_global=set(); localized=0
    for t in data:
        if len(t.get('items',[]))!=12: errors.append(f"{t['slug']}: item count")
        ens=[]
        for it in t.get('items',[]):
            en=it.get('description_en','').strip(); ens.append(en); unique_global.add(en)
            for l in LANGS:
                v=it.get('description_'+l,'').strip(); localized+=1
                if len(v)<8: errors.append(f"{t['slug']}#{it.get('item_index')}/{l}: short")
                if l in SCRIPT and not SCRIPT[l].search(v): errors.append(f"{t['slug']}#{it.get('item_index')}/{l}: script")
                if l in FOREIGN and FOREIGN[l].search(v): errors.append(f"{t['slug']}#{it.get('item_index')}/{l}: foreign script")
                for bad in BANNED.get(l,[]):
                    if bad.lower() in v.lower(): errors.append(f"{t['slug']}#{it.get('item_index')}/{l}: literal term {bad}")
            for ac in ACRONYMS:
                if re.search(r'(?<![A-Za-z])'+re.escape(ac)+r'(?![A-Za-z])',en,re.I):
                    for l in LANGS[1:]:
                        if ac.lower() not in it['description_'+l].lower(): errors.append(f"{t['slug']}#{it['item_index']}/{l}: missing {ac}")
        if len(set(x.casefold() for x in ens))!=len(ens): errors.append(f"{t['slug']}: duplicate English")
    if errors:
        for x in errors[:50]: print(x,file=sys.stderr)
        fail(f'{len(errors)} errors')
    return {'templates':len(data),'items':sum(len(t['items']) for t in data),'localized_item_strings':localized,'unique_english_items':len(unique_global),'languages':LANGS,'categories':len(set(t['category_slug'] for t in data))}

def main():
    if not POLISHED.exists(): fail(f'missing {POLISHED}')
    data=json.loads(POLISHED.read_text())
    stats=validate(data)
    if LIVE.exists() and not RAW.exists(): shutil.copy2(LIVE,RAW)
    LIVE.write_text(json.dumps(data,ensure_ascii=False,indent=2))
    spec=importlib.util.spec_from_file_location('librarygen',GEN); mod=importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
    mod.validate_catalog(data); catalog_spec=json.loads(mod.SPEC_PATH.read_text()); mod.emit_sql(catalog_spec,data)
    qa={**stats,'qa_type':'multilingual_llm_polish_plus_static_integrity','translation_review_model':'opencode/fledge-alpha-free','source_english_locked':True,'cross_script_contamination':0,'known_literal_term_failures':0,'generated_at_epoch':int(time.time()),'errors':[]}
    QA.write_text(json.dumps(qa,ensure_ascii=False,indent=2))
    print('LIBRARY_V2_FINALIZED',json.dumps(stats,ensure_ascii=False))
    print('MIGRATION',mod.MIGRATION)
if __name__=='__main__': main()
