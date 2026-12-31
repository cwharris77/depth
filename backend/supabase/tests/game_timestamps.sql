-- Run on a local stack. Roll back fixtures and the simulated legacy result.
begin;

insert into public.schedules (team_id, season) values ('bills', 2099), ('ravens', 2099)
on conflict do nothing;

do $$
declare
  g public.games%rowtype;
  previous_change timestamptz;
  arrival timestamptz;
begin
  insert into public.games (game_id, season, game_type, home_team_id, away_team_id)
  values ('test-score-time', 2099, 'REG', 'bills', 'ravens') returning * into strict g;
  previous_change := g.updated_at;

  update public.games set home_score = 0 where game_id = g.game_id returning * into strict g;
  assert g.updated_at > previous_change, 'a changed game must advance updated_at';
  assert g.first_score_at is null, 'one score alone is incomplete';
  previous_change := g.updated_at;

  insert into public.games (game_id, season, game_type, home_team_id, away_team_id, home_score, away_score)
  values ('test-score-time', 2099, 'REG', 'bills', 'ravens', 0, 14)
  on conflict (game_id) do update set home_score = excluded.home_score, away_score = excluded.away_score
  returning * into strict g;
  assert g.updated_at > previous_change, 'the first score must advance updated_at';
  arrival := g.first_score_at;
  assert arrival = g.updated_at, 'a shutout is a complete score';

  update public.games set updated_at = '2001-01-01Z', first_score_at = null
    where game_id = g.game_id;
  assert not found, 'replaying a result must skip the write';

  update public.games set market_updated_at = clock_timestamp()
    where game_id = g.game_id returning * into strict g;
  assert g.market_updated_at is not null and g.updated_at = arrival
    and g.first_score_at = arrival, 'observing the same market must preserve both game times';

  update public.games set away_score = 17 where game_id = g.game_id returning * into strict g;
  assert g.updated_at > arrival and g.first_score_at = arrival,
    'a score correction advances only the last change';

  update public.games set away_score = null where game_id = g.game_id;
  update public.games set away_score = 17 where game_id = g.game_id returning * into strict g;
  assert g.first_score_at = arrival, 'restoring a score must preserve its first arrival';

  insert into public.games (game_id, season, game_type, home_team_id, away_team_id, home_score, away_score)
  values ('test-final-insert', 2099, 'REG', 'bills', 'ravens', 7, 7) returning * into strict g;
  assert g.first_score_at = g.updated_at, 'a tied result on insert has an arrival';

  update public.games set gametime = '20:15'
    where game_id = 'test-score-time' returning * into strict g;
  assert g.first_score_at = arrival, 'a schedule change must preserve first arrival';
end;
$$;

-- Simulate a game that was already scored at migration time.
alter table public.games disable trigger stamp_game_changes;
insert into public.games (game_id, season, game_type, home_team_id, away_team_id,
                          home_score, away_score, score_predates_tracking)
values ('test-legacy-score', 2099, 'REG', 'bills', 'ravens', 10, 7, true);
alter table public.games enable trigger stamp_game_changes;

update public.games set home_score = null where game_id = 'test-legacy-score';
update public.games set home_score = 10 where game_id = 'test-legacy-score';
do $$
begin
  assert (select first_score_at is null from public.games where game_id = 'test-legacy-score'),
    'restoring a legacy result must not invent an arrival';
end;
$$;

rollback;
