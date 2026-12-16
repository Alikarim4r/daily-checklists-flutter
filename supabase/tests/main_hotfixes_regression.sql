-- Regression checks for the main-branch hotfixes after every migration ran.
DO $test$
DECLARE
  offenders text;
BEGIN
  SELECT string_agg(oid::regprocedure::text, ', ')
  INTO offenders
  FROM pg_proc
  WHERE pronamespace = 'public'::regnamespace
    AND pg_get_functiondef(oid) LIKE '%errcode = ''40001''%';
  IF offenders IS NOT NULL THEN
    RAISE EXCEPTION 'Stale-version errors still use SQLSTATE 40001: %', offenders;
  END IF;

  IF pg_get_functiondef('public.can_write_checklist_media(text)'::regprocedure)
     NOT LIKE '%inspection.review_status in (''draft'', ''returned'')%' THEN
    RAISE EXCEPTION 'Returned drafts cannot upload evidence';
  END IF;

  IF to_regprocedure('public.detach_checklist_item_photo(uuid,uuid,integer,text,text,text)') IS NULL
     AND NOT EXISTS (
       SELECT 1 FROM pg_proc
       WHERE pronamespace = 'public'::regnamespace
         AND proname = 'detach_checklist_item_photo'
     ) THEN
    RAISE EXCEPTION 'detach_checklist_item_photo is missing';
  END IF;
END;
$test$;
