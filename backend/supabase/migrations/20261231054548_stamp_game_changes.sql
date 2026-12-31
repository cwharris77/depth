-- Existing scores have no reliable arrival time. Leave them unknown on later replays.
-- Most games already have results. Set the marker on existing rows without rewriting
-- them, then clear it only for games that have yet to receive a complete score.
alter table public.games
  add column first_score_at timestamptz,
  add column score_predates_tracking boolean not null default true;
alter table public.games alter column score_predates_tracking set default false;
update public.games set score_predates_tracking = false
where home_score is null or away_score is null;

comment on column public.games.first_score_at is
  'When both scores were first stored together. Null until observed or if the result predates tracking.';
comment on column public.games.updated_at is
  'Last change to game data, excluding market observation time. Older rows may still show insertion time.';

create function private.stamp_game_changes()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.updated_at := clock_timestamp();
    new.first_score_at := null;
    new.score_predates_tracking := false;
  else
    new.first_score_at := old.first_score_at;
    new.score_predates_tracking := old.score_predates_tracking;
    new.updated_at := old.updated_at;
    if (to_jsonb(new) - 'market_updated_at') = (to_jsonb(old) - 'market_updated_at') then
      return new;
    end if;
    new.updated_at := clock_timestamp();
  end if;

  if new.home_score is not null and new.away_score is not null
     and new.first_score_at is null
     and not new.score_predates_tracking then
    new.first_score_at := new.updated_at;
  end if;
  return new;
end;
$$;

-- Run before zz_skip_unchanged so a replay cannot change either server-owned timestamp.
create trigger stamp_game_changes before insert or update on public.games
for each row execute function private.stamp_game_changes();
