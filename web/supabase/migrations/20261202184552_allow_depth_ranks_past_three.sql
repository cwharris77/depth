-- IOS-COMPATIBILITY:
-- Safe after App Store build 950 is LIVE.
-- Gate minimum: 950.
-- Old behavior preserved until then: yes. The migration rejects a lower gate.
-- Rollback: pause writers, export ranks above 3, rebuild current seats,
-- then clamp historical ranks while preserving player_order before restoring and
-- validating the depth_rank between 1 and 3 constraints.
do $$
begin
  if not exists (
    select 1 from public.app_config where id and minimum_supported_build >= 950
  ) then
    raise exception 'Depth ranks require minimum supported build 950 or newer';
  end if;
end
$$;

alter table public.depth_chart_entries
  drop constraint depth_chart_entries_depth_rank_check,
  add constraint depth_chart_entries_depth_rank_check check (depth_rank > 0) not valid;
alter table public.roster_history
  drop constraint roster_history_depth_rank_check,
  add constraint roster_history_depth_rank_check check (depth_rank > 0) not valid;

alter table public.depth_chart_entries validate constraint depth_chart_entries_depth_rank_check;
alter table public.roster_history validate constraint roster_history_depth_rank_check;
