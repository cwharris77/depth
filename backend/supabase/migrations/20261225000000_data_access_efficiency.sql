-- Indexes for the player history lookup, which filters roster_history by either id OR a name
-- pattern. Without an index on each arm of the OR the whole table is scanned.
create index if not exists roster_history_espn_id_idx on public.roster_history (espn_id);
create index if not exists roster_history_gsis_id_idx on public.roster_history (gsis_id);

-- Redundant with a primary key or composite index, or never used. Each one costs every write.
drop index if exists public.player_stats_player_id_idx;
drop index if exists public.player_stats_team_id_idx;
drop index if exists public.draft_picks_team_season_idx;
drop index if exists public.uniforms_team_id_idx;

-- auth.uid() inside a scalar subquery is evaluated once per statement instead of once per row.
alter policy "own settings" on public.user_settings
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
alter policy "own overrides" on public.depth_overrides
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
alter policy "own shares insert" on public.shared_boards
  with check ((select auth.uid()) = user_id);
alter policy "own shares delete" on public.shared_boards
  using ((select auth.uid()) = user_id);

-- Ingest upserts whole seasons and stamps updated_at on every row, so an unchanged row was
-- still rewritten. Skipping it makes updated_at mean "last changed", so this is left off tables
-- whose updated_at is read as a freshness time or an ingest window (team_season_stats,
-- team_line_stats, player_recent_snaps).
create or replace function public.skip_unchanged_ingest_row()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if (to_jsonb(new) - 'updated_at') = (to_jsonb(old) - 'updated_at') then
    return null;
  end if;
  return new;
end;
$$;

do $$
declare
  target text;
begin
  foreach target in array array[
    'teams', 'brand_colors', 'players', 'player_stats', 'roster_history', 'schedules', 'games',
    'team_stats', 'team_coach_seasons', 'team_formations', 'draft_picks', 'special_teams_slots'
  ] loop
    execute format('drop trigger if exists zz_skip_unchanged on public.%I', target);
    execute format(
      'create trigger zz_skip_unchanged before update on public.%I '
      'for each row execute function public.skip_unchanged_ingest_row()',
      target
    );
  end loop;
end;
$$;

-- Replaces one team's depth chart atomically, touching only the seats that changed.
create or replace function public.replace_depth_chart(p_team_id text, p_entries jsonb)
returns void
language sql
security invoker
set search_path = ''
as $$
  delete from public.depth_chart_entries d
  where d.team_id = p_team_id
    and not exists (
      select 1
      from jsonb_to_recordset(p_entries) as e(position text, depth_rank int)
      where e.position = d.position and e.depth_rank = d.depth_rank
    );

  insert into public.depth_chart_entries (team_id, position, depth_rank, player_id, updated_at)
  select p_team_id, e.position, e.depth_rank, e.player_id, now()
  from jsonb_to_recordset(p_entries) as e(position text, depth_rank int, player_id text)
  on conflict (team_id, position, depth_rank) do update
    set player_id = excluded.player_id, updated_at = excluded.updated_at
    where public.depth_chart_entries.player_id is distinct from excluded.player_id;
$$;

revoke all on function public.replace_depth_chart(text, jsonb) from public, anon, authenticated;
grant execute on function public.replace_depth_chart(text, jsonb) to service_role;
