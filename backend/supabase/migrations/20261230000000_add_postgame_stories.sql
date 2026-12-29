-- Short stories about notable games, one row per game. A row exists only once its story has
-- been approved, so everything here is safe to show. The app reads the newest rows for the Feed.
create table public.postgame_stories (
  game_id text primary key,
  season int not null,
  week int not null,
  -- The team the headline leads with, whose logo stands beside it.
  team_id text not null references public.teams(id),
  away_team_id text not null references public.teams(id),
  home_team_id text not null references public.teams(id),
  away_score int not null,
  home_score int not null,
  headline text not null check (headline <> ''),
  body text not null check (body <> ''),
  -- The stat card: {"title", "kind", "rows": [{"label", "value", "highlight"}]}.
  card jsonb not null,
  source_line text not null,
  published_at timestamptz not null default now()
);

create index postgame_stories_published_at_idx on public.postgame_stories (published_at desc);

revoke all on public.postgame_stories from anon, authenticated;
grant select on public.postgame_stories to anon, authenticated;
grant select, insert, update, delete on public.postgame_stories to service_role;
alter table public.postgame_stories enable row level security;
create policy "public read" on public.postgame_stories
  for select to anon, authenticated using (true);
