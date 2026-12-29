-- League highlights: the few events a reader is shown about teams they don't follow.
-- The flag is set as an event is stored, so every writer follows one rule and the Feed
-- needs only one more filter.
--
-- IOS-COMPATIBILITY: additive only. Shipped builds select named columns and are unaffected.

alter table public.draft_picks
  add column probowls smallint check (probowls >= 0),
  add column allpro smallint check (allpro >= 0);

-- Hand-kept exceptions to the honors rule, edited in the dashboard.
create table public.star_player_overrides (
  player_id text primary key,
  is_star boolean not null,
  note text,
  updated_at timestamptz not null default now()
);
comment on table public.star_player_overrides is
  'Adds or removes a star against the honors rule. Read by the team_events trigger.';
revoke all on public.star_player_overrides from anon, authenticated;
grant select, insert, update, delete on public.star_player_overrides to service_role;
alter table public.star_player_overrides enable row level security;

alter table public.team_events add column league_highlight boolean not null default false;

-- The Feed's highlight arm of `team_id in (...) or league_highlight`.
create index team_events_highlight_created_idx on public.team_events (created_at desc)
  where league_highlight;

create function public.is_star_player(id text)
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce(
    (select o.is_star from public.star_player_overrides o where o.player_id = id),
    (select coalesce(d.probowls, 0) >= 3 or coalesce(d.allpro, 0) >= 1
      from public.draft_picks d where d.player_id = id),
    false);
$$;

revoke execute on function public.is_star_player(text) from public, anon, authenticated;
grant execute on function public.is_star_player(text) to service_role;

-- Transactions often name a player without an id. A name two players share matches neither.
create function public.player_id_by_name(player_name text)
returns text
language sql
stable
set search_path = ''
as $$
  select min(p.id) from public.players p
  where lower(p.name) = lower(player_name)
  having count(*) = 1;
$$;

revoke execute on function public.player_id_by_name(text) from public, anon, authenticated;
grant execute on function public.player_id_by_name(text) to service_role;

create function public.mark_league_highlight() returns trigger
language plpgsql
set search_path = ''
as $$
declare
  pro_bowls smallint;
  all_pros smallint;
  forced boolean;
  seasons integer;
  star boolean := false;
begin
  -- The starter is back, or replaced for good, so his absence is no longer news.
  if new.event_type = 'starter_change'
    or (new.event_type = 'starter_availability' and new.payload ->> 'direction' = 'back') then
    update public.team_events e set league_highlight = false
    where e.league_highlight
      and e.team_id = new.team_id
      and e.event_type = 'starter_availability'
      and e.payload ->> 'starter_id' = new.payload ->>
        case new.event_type when 'starter_change' then 'previous_player_id' else 'starter_id' end
      and e.occurred_at <= new.occurred_at;
  end if;

  if new.event_type in ('record_chase', 'historic_week') then
    new.league_highlight := true;
  elsif new.event_type = 'starter_change' then
    -- A new quarterback, or a job a star won or lost.
    star := public.is_star_player(new.player_id)
      or public.is_star_player(new.payload ->> 'previous_player_id');
    new.league_highlight := star or coalesce(new.payload ->> 'position' = 'QB', false);
  elsif new.event_type in ('signing', 'cut') then
    star := public.is_star_player(
      coalesce(new.player_id, public.player_id_by_name(new.payload ->> 'player_name')));
    -- Practice squad moves aren't news, and a move the source lists again is told once.
    new.league_highlight := star
      and coalesce(new.payload ->> 'scope', '') not ilike '%practice squad%'
      and not exists (
        select 1 from public.team_events e
        where e.league_highlight
          and e.event_type = new.event_type
          and e.team_id = new.team_id
          and e.payload ->> 'player_name' = new.payload ->> 'player_name'
          and e.occurred_at > new.occurred_at - interval '7 days'
      );
  elsif new.event_type = 'trade' and new.payload ->> 'direction' = 'in' then
    -- One side of the trade only, and once when the source lists it again days later.
    new.league_highlight := not exists (
      select 1 from public.team_events e
      where e.league_highlight
        and e.event_type = 'trade'
        and e.team_id = new.team_id
        and e.payload ->> 'player_name' = new.payload ->> 'player_name'
        and e.occurred_at > new.occurred_at - interval '7 days'
    );
    star := public.is_star_player(
      coalesce(new.player_id, public.player_id_by_name(new.payload ->> 'player_name')));
    select count(distinct h.season) into seasons
    from public.roster_history h
    where h.team_id = new.payload ->> 'other_team_id'
      and (h.espn_id = new.player_id
        or (new.player_id is null and h.name = new.payload ->> 'player_name'));
    if seasons >= 2 then
      new.payload := new.payload || jsonb_build_object('seasons_there', seasons);
    end if;
  elsif new.event_type = 'starter_availability'
    and new.payload ->> 'direction' is distinct from 'back' then
    -- The event's player is the backup stepping in; the absent starter is in the payload.
    forced := public.is_star_player(new.payload ->> 'starter_id');
    -- A quarterback sitting out is a change at quarterback, star or not.
    new.league_highlight := forced or coalesce(new.payload ->> 'position' = 'QB', false);
    star := forced;
    if forced then
      select d.probowls, d.allpro into pro_bowls, all_pros
      from public.draft_picks d where d.player_id = new.payload ->> 'starter_id';
    end if;
    if forced and coalesce(pro_bowls, 0) >= 3 then
      new.payload := new.payload || jsonb_build_object('honor', pro_bowls || '× Pro Bowl');
    elsif forced and coalesce(all_pros, 0) >= 1 then
      new.payload := new.payload || jsonb_build_object('honor', 'All-Pro');
    end if;
  end if;
  -- The Feed ranks league news by this.
  if star then
    new.payload := new.payload || jsonb_build_object('star', true);
  end if;
  return new;
end;
$$;
revoke all on function public.mark_league_highlight() from public, anon, authenticated;

create trigger mark_league_highlight before insert on public.team_events
  for each row execute function public.mark_league_highlight();

-- A cleared player has left the source's injury list, so what he had comes from the news of
-- his absence.
create function public.carry_returning_injury() returns trigger
language plpgsql
set search_path = ''
as $$
declare
  hurt text;
begin
  if new.payload ->> 'injury' is null
    and new.event_type = 'injury_change' and new.payload ->> 'designation' = '' then
    select e.payload ->> 'injury' into hurt
    from public.team_events e
    where e.team_id = new.team_id
      and e.payload ->> 'injury' is not null
      and (e.payload ->> 'starter_id' = new.player_id
        or (e.event_type = 'injury_change' and e.player_id = new.player_id))
      and e.occurred_at > new.occurred_at - interval '1 year'
    order by e.occurred_at desc
    limit 1;
    if hurt is not null then
      new.payload := new.payload || jsonb_build_object('injury', hurt);
    end if;
  end if;
  return new;
end;
$$;
revoke all on function public.carry_returning_injury() from public, anon, authenticated;

create trigger carry_returning_injury before insert on public.team_events
  for each row execute function public.carry_returning_injury();

-- Events already stored, as far back as the Feed reads. Star honors arrive with the next
-- draft picks ingest, so earlier absences are not marked.
update public.team_events set league_highlight = true
where created_at > now() - interval '31 days'
  and (event_type in ('record_chase', 'historic_week')
    or (event_type in ('starter_change', 'starter_availability')
      and payload ->> 'direction' is distinct from 'back' and payload ->> 'position' = 'QB')
    or (event_type = 'starter_change' and (public.is_star_player(player_id)
      or public.is_star_player(payload ->> 'previous_player_id')))
    or (event_type = 'trade' and payload ->> 'direction' = 'in'));

update public.team_events o set league_highlight = false
where o.league_highlight
  and o.event_type = 'starter_availability'
  and exists (
    select 1 from public.team_events n
    where n.team_id = o.team_id
      and n.occurred_at >= o.occurred_at
      and ((n.event_type = 'starter_availability' and n.payload ->> 'direction' = 'back'
          and n.payload ->> 'starter_id' = o.payload ->> 'starter_id')
        or (n.event_type = 'starter_change'
          and n.payload ->> 'previous_player_id' = o.payload ->> 'starter_id'))
  );
