# Checklist Library Content Pipeline

The professional online library is generated from structured, reviewed content rather than hand-written SQL.

Quality rules enforced before publication:
- Every checklist has at least 12 distinct active inspection items.
- Every active item contains EN, AR, BN, HI, ML, TL and TA text.
- Script checks catch accidental missing Arabic/Bengali/Devanagari/Malayalam/Tamil translations.
- No exact duplicate English items are allowed within a checklist.
- Published templates declare exactly the seven supported field languages.
- PostgreSQL repeats the completeness check at publication time.

`build_library_v2_migration.py` converts `.scratch/library_v2/catalog_generated.json` into the versioned Supabase migration. Existing library templates are upgraded to v2; newly introduced templates start at v1. Installed organization copies are not mutated in place, so CheckAdmin can show an available library update.
