-- IOS-COMPATIBILITY:
-- Safe after App Store build 950 is LIVE.
-- Gate minimum: 950.
-- Old behavior preserved until then: yes. No app build or web read path selects these tables.
-- Rollback: recreate the tables from the earlier migrations that defined them, then restore
-- the ingest writes and reload from the nflverse releases or the archived assets.

-- Per-source nflverse tables. Stat history is served from precomputed files. Source assets
-- are archived gzipped under the stat bucket's `_raw/` prefix: the stat-file build stores what
-- it fetches, and the source archive script stores play charting, season-grain player stats and
-- season QBR. Every source remains re-fetchable from nflverse. Dropping releases the tables'
-- storage immediately.
drop table
  public.nflverse_player_season,
  public.nflverse_player_week,
  public.pfr_player_week,
  public.ngs_player_week,
  public.ftn_play,
  public.espn_qbr_week,
  public.espn_qbr_season;
