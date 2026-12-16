-- Re-apply the main-branch production hotfixes after the reference-branch
-- migrations. On a fresh install the numbered files 036/037 sort before the
-- timestamped 2026* files, and 20261006110000 / 20261010113500 recreate
-- functions that still raise SQLSTATE 40001 for a stale optimistic version.
-- 40001 can trigger automatic retry loops in API consumers and exhaust the
-- PostgREST connection pool (PGRST003 / 504), so the stale-version error must
-- be the business error P0001. Only the error code changes; locks,
-- validation, permissions and data are untouched. Idempotent.
DO $migration$
DECLARE
  routine record;
  definition text;
  revised text;
BEGIN
  FOR routine IN
    SELECT oid
    FROM pg_proc
    WHERE pronamespace = 'public'::regnamespace
      AND pg_get_functiondef(oid) LIKE '%errcode = ''40001''%'
  LOOP
    definition := pg_get_functiondef(routine.oid);
    IF definition NOT LIKE '%was changed by another session; reload and retry%' THEN
      RAISE EXCEPTION 'Unexpected true serialization-failure handling in %',
        routine.oid::regprocedure;
    END IF;
    revised := replace(definition,
      'errcode = ''40001''', 'errcode = ''P0001''');
    EXECUTE revised;
  END LOOP;
END;
$migration$;

-- Same guarantee as 037: a returned draft is editable, so its evidence
-- upload must be allowed too. No-op when already applied.
DO $migration$
DECLARE
  definition text;
BEGIN
  definition := pg_get_functiondef('public.can_write_checklist_media(text)'::regprocedure);
  IF definition LIKE '%inspection.review_status in (''draft'', ''returned'')%' THEN
    RETURN;
  END IF;
  IF definition NOT LIKE '%inspection.review_status = ''draft''%' THEN
    RAISE EXCEPTION 'Unexpected media-write guard; manual review required';
  END IF;
  EXECUTE replace(definition,
    'inspection.review_status = ''draft''',
    'inspection.review_status in (''draft'', ''returned'')');
END;
$migration$;
