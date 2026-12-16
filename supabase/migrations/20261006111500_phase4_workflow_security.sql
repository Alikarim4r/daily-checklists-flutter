-- Phase 4 hardening: workflow RPCs are authenticated-only.
-- Older migrations granted EXECUTE broadly; revoke inherited PUBLIC/anon access.

revoke all on function public.save_checklist_inspection(
  uuid, bigint, jsonb, jsonb
) from public, anon;
grant execute on function public.save_checklist_inspection(
  uuid, bigint, jsonb, jsonb
) to authenticated;

revoke all on function public.submit_checklist_inspection(
  uuid, bigint
) from public, anon;
grant execute on function public.submit_checklist_inspection(
  uuid, bigint
) to authenticated;

revoke all on function public.admin_approve_inspection(
  uuid, bigint
) from public, anon;
grant execute on function public.admin_approve_inspection(
  uuid, bigint
) to authenticated;

revoke all on function public.manager_return_checklist_inspection(
  uuid, bigint, text
) from public, anon;
grant execute on function public.manager_return_checklist_inspection(
  uuid, bigint, text
) to authenticated;

revoke all on function public.manager_return_checklist_inspection(
  uuid, bigint, text, integer[]
) from public, anon;
grant execute on function public.manager_return_checklist_inspection(
  uuid, bigint, text, integer[]
) to authenticated;

revoke all on function public.manager_reject_checklist_inspection(
  uuid, bigint, text
) from public, anon;
grant execute on function public.manager_reject_checklist_inspection(
  uuid, bigint, text
) to authenticated;

revoke all on function public.owner_cancel_checklist_inspection(
  uuid, bigint, text
) from public, anon;
grant execute on function public.owner_cancel_checklist_inspection(
  uuid, bigint, text
) to authenticated;

revoke all on function public.reopen_approved_checklist_inspection(
  uuid, bigint, text
) from public, anon;
grant execute on function public.reopen_approved_checklist_inspection(
  uuid, bigint, text
) to authenticated;

revoke all on function public.admin_set_reopen_permission(
  uuid, boolean
) from public, anon;
grant execute on function public.admin_set_reopen_permission(
  uuid, boolean
) to authenticated;

revoke all on function public.can_reopen_approved_inspections()
  from public, anon;
grant execute on function public.can_reopen_approved_inspections()
  to authenticated;
