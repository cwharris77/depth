-- Whether a team has clinched or been eliminated this season, from the same ESPN standings
-- fetch as playoff_seed. Null while the team's season is undecided.
alter table public.team_stats
  add column playoff_status text
  check (playoff_status in ('bye', 'division', 'playoffs', 'eliminated'));
