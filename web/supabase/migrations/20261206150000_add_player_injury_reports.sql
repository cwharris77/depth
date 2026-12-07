-- Weekly injury reports from nflverse (injuries_<season>.csv), one row per player per
-- team-week. Statuses are normalized by the ingest transform; only public football-status
-- fields are stored (no medical detail beyond the body-part text the report publishes).
-- `source_updated_at` is the release asset's updated_at: the feed has no per-row report
-- date, so readers derive freshness from it and the latest week present.
create table player_injury_reports (
  team_id text not null references teams(id) on delete cascade,
  season int not null check (season >= 2009),
  week int not null check (week between 1 and 22),
  player_id text not null,
  report_status text check (report_status in ('out', 'doubtful', 'questionable')),
  practice_status text check (practice_status in ('did_not_participate', 'limited', 'full')),
  primary_injury text,
  secondary_injury text,
  source text not null check (source = 'nflverse-injuries'),
  source_updated_at timestamptz not null,
  ingested_at timestamptz not null default now(),
  primary key (season, week, team_id, player_id)
);

create index player_injury_reports_team_season_week_idx
  on player_injury_reports (team_id, season, week desc);

revoke all on player_injury_reports from anon, authenticated, service_role;
grant select on player_injury_reports to anon, authenticated;
grant select, insert, update, delete on player_injury_reports to service_role;

alter table player_injury_reports enable row level security;
create policy "public read" on player_injury_reports
  for select to anon, authenticated using (true);
