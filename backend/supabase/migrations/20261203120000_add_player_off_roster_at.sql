-- When the ESPN ingest last found a player on no roster it fetched. A player's row and
-- team_id are kept after a departure, so team_id then means the last known team. Null
-- while the player is rostered.
alter table public.players add column off_roster_at timestamptz;
