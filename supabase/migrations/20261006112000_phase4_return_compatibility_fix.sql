-- Phase 4 compatibility fix: checklist_response enum values are lower-case.
create or replace function public.manager_return_checklist_inspection(
  p_inspection_id uuid,
  p_expected_version bigint,
  p_reason text
)
returns bigint
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_indexes integer[];
begin
  select array_agg(item.item_index order by item.item_index)
  into v_indexes
  from public.checklist_inspection_items item
  where item.inspection_id = p_inspection_id
    and item.response is not null
    and item.response <> 'na'
    and (
      (item.default_answer = 'Y' and item.response <> 'yes')
      or (item.default_answer = 'N' and item.response <> 'no')
    );

  if coalesce(array_length(v_indexes, 1), 0) = 0 then
    select array_agg(item.item_index order by item.item_index)
    into v_indexes
    from public.checklist_inspection_items item
    where item.inspection_id = p_inspection_id;
  end if;

  return public.manager_return_checklist_inspection(
    p_inspection_id,
    p_expected_version,
    p_reason,
    v_indexes
  );
end;
$$;

revoke all on function public.manager_return_checklist_inspection(
  uuid, bigint, text
) from public, anon;
grant execute on function public.manager_return_checklist_inspection(
  uuid, bigint, text
) to authenticated;
