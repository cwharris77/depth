-- The all-teams feed reads every team's events in the order they were recorded, a page at a
-- time. The existing index leads with team_id, so that read would sort the whole table.
-- `id` breaks ties between events written in one transaction, which share a created_at.
create index team_events_created_idx on public.team_events (created_at desc, id desc);
