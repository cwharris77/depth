-- Run with psql -v ON_ERROR_STOP=1 against local Supabase after migrations. Rolls back.
begin;
insert into public.teams select (jsonb_populate_record(t, '{"id":"zz-test"}')).* from public.teams t limit 1;
insert into public.roster_history (season, team_id, gsis_id, espn_id, name, position, depth_rank, player_order)
values (2024, 'zz-test', 'zz1', 'zz-moved', 'Moved', 'G', 1, 1), (2025, 'zz-test', 'zz1', 'zz-moved', 'Moved', 'G', 1, 1);
insert into public.players (id, team_id, name, position, status) values ('zz-vet', 'zz-test', 'Vet', 'CB', 'Healthy');
insert into public.draft_picks (player_id, season, probowls, allpro) values ('zz-vet', 2018, 4, 0);
insert into public.star_player_overrides (player_id, is_star) values ('zz-star', true);
insert into public.team_events (dedupe_key, event_type, tier, team_id, player_id, headline, payload, source, occurred_at)
select 'zz:' || k, t, 'big_moments', 'zz-test', p, 'x', d::jsonb, s, now()
from (values
  ('qb', 'starter_change', null, '{"position":"QB"}', 'espn_depth_chart'),
  ('rg', 'starter_change', null, '{"position":"RG"}', 'espn_depth_chart'),
  ('in', 'trade', 'zz-moved', '{"direction":"in","other_team_id":"zz-test","player_name":"Moved"}', 'espn_transactions'),
  ('out', 'trade', null, '{"direction":"out"}', 'espn_transactions'),
  ('star', 'starter_availability', 'zz-backup', '{"direction":"out","starter_id":"zz-star"}', 'espn_depth_chart'),
  ('back', 'starter_availability', 'zz-star', '{"direction":"back","starter_id":"zz-star"}', 'espn_depth_chart'),
  ('vet', 'starter_availability', 'zz-backup', '{"direction":"out","starter_id":"zz-vet"}', 'espn_depth_chart'),
  ('cover', 'starter_availability', 'zz-vet', '{"direction":"out","starter_id":"zz-nobody"}', 'espn_depth_chart'),
  ('qbout', 'starter_availability', 'zz-backup', '{"direction":"out","position":"QB"}', 'espn_depth_chart'),
  ('in2', 'trade', 'zz-moved', '{"direction":"in","player_name":"Moved"}', 'espn_transactions'),
  ('lost', 'starter_change', 'zz-backup', '{"position":"LT","previous_player_id":"zz-vet"}', 'espn_depth_chart'),
  ('plain', 'starter_change', 'zz-backup', '{"position":"LT","previous_player_id":"zz-nobody"}', 'espn_depth_chart'),
  ('other', 'starter_availability', 'zz-nobody', '{"direction":"out"}', 'espn_depth_chart')
) as v(k, t, p, d, s);
do $$
declare got text;
begin
  select string_agg(dedupe_key, ',' order by dedupe_key) into got
  from public.team_events where team_id = 'zz-test' and league_highlight;
  -- Absences that ended, by a return or a new starter, are no longer news.
  if got is distinct from 'zz:in,zz:lost,zz:qb,zz:qbout' then
    raise exception 'Unexpected highlights: %', got;
  end if;
  select concat_ws(',',
    (select payload ->> 'seasons_there' from public.team_events where dedupe_key = 'zz:in'),
    (select payload ->> 'honor' from public.team_events where dedupe_key = 'zz:vet')) into got;
  if got is distinct from '2,4× Pro Bowl' then
    raise exception 'Unexpected payload: %', got;
  end if;
end $$;
insert into public.team_events
  (dedupe_key, event_type, tier, team_id, player_id, headline, source, occurred_at, payload)
select 'zz:' || k, 'injury_change', 'everything', 'zz-test', 'zz-hurt', 'x', 'espn_injuries', now(), p::jsonb
from (values ('hurt', '{"designation":"Out","injury":"Shoulder"}')) as v(k, p);
insert into public.team_events
  (dedupe_key, event_type, tier, team_id, player_id, headline, source, occurred_at, payload)
values ('zz:cleared', 'injury_change', 'everything', 'zz-test', 'zz-hurt', 'x', 'espn_injuries',
  now(), '{"designation":""}');
do $$
begin
  if (select payload ->> 'injury' from public.team_events where dedupe_key = 'zz:cleared')
    is distinct from 'Shoulder' then
    raise exception 'The cleared event lost what he had';
  end if;
end $$;
insert into public.team_events
  (dedupe_key, event_type, tier, team_id, player_id, headline, source, occurred_at, payload)
select 'zz:' || k, t, 'everything', 'zz-test', null, 'x', 'espn_transactions', now(), p::jsonb
from (values ('signed', 'signing', '{"player_name":"Vet"}')) as v(k, t, p);
insert into public.team_events
  (dedupe_key, event_type, tier, team_id, player_id, headline, source, occurred_at, payload)
select 'zz:' || k, t, 'everything', 'zz-test', null, 'x', 'espn_transactions', now(), p::jsonb
from (values
  ('again', 'signing', '{"player_name":"Vet"}'),
  ('squad', 'cut', '{"player_name":"Vet","scope":"from the practice squad"}'),
  ('nobody', 'cut', '{"player_name":"Nobody"}')
) as v(k, t, p);
do $$
declare got text;
begin
  select string_agg(dedupe_key, ',' order by dedupe_key) into got
  from public.team_events
  where team_id = 'zz-test' and league_highlight and event_type in ('signing', 'cut');
  if got is distinct from 'zz:signed' then
    raise exception 'Unexpected roster highlights: %', got;
  end if;
  if (select payload ->> 'star' from public.team_events where dedupe_key = 'zz:signed')
    is distinct from 'true' then
    raise exception 'The star signing is not marked as one';
  end if;
end $$;
rollback;
