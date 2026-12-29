// Which job may write each table, and which source a column comes from where two share one.
// The test beside this file fails when a script writes a table it is not listed for. The
// column splits are described here but not checked.

export interface TableOwner {
  writers: string[];
  /** How a shared table is divided. Required when more than one source writes it. */
  split?: string;
}

const ESPN = 'scripts/ingest-espn.mts';
const NFLVERSE = 'scripts/ingest-nflverse.mts';
const ROSTERS = 'scripts/ingest-nflverse-rosters.mts';
const STAT_FILES = 'scripts/build-stat-files.mts';
const NOTIFY = 'scripts/send-team-notifications.mts';
const REPLAY = 'scripts/replay-team-event-fixture.mts';

export const TABLE_OWNERS: Record<string, TableOwner> = {
  // Current rosters and team identity: ESPN.
  brand_colors: { writers: [ESPN] },
  depth_chart_entries: { writers: [ESPN] },
  players: { writers: [ESPN] },
  special_teams_slots: { writers: [ESPN] },
  teams: {
    writers: [ESPN, REPLAY],
    split: 'The replay script only adds and removes its own fixture team.',
  },

  // Games, stats and history: nflverse.
  draft_picks: { writers: [NFLVERSE] },
  player_injury_reports: { writers: [NFLVERSE, 'lib/nflverse/injuries-ingest.ts'] },
  player_recent_snaps: { writers: [NFLVERSE] },
  player_stats: { writers: [NFLVERSE] },
  roster_history: { writers: [ROSTERS] },
  team_formations: { writers: [NFLVERSE] },
  team_line_stats: { writers: [NFLVERSE] },
  team_season_stats: { writers: [NFLVERSE] },

  // Shared tables.
  games: {
    writers: [ESPN, NFLVERSE],
    split: 'ESPN writes preseason rows; nflverse writes regular-season and playoff rows.',
  },
  schedules: {
    writers: [ESPN, NFLVERSE],
    split: 'Both add the (team, season) anchor rows that games reference.',
  },
  team_coach_seasons: {
    writers: [ESPN, NFLVERSE],
    split: 'ESPN owns the current season; nflverse only inserts seasons that are missing.',
  },
  team_stats: {
    writers: [ESPN, NFLVERSE],
    split: 'ESPN writes playoff_seed and playoff_status; nflverse writes every other column.',
  },

  // Approved postgame stories.
  postgame_stories: { writers: ['scripts/publish-stories.mts'] },

  // Operational records.
  ingestion_runs: { writers: [ESPN, NFLVERSE, ROSTERS, STAT_FILES] },
  push_devices: { writers: [NOTIFY] },
  team_event_deliveries: { writers: [NOTIFY] },
  team_events: {
    writers: ['lib/events/write-team-events.ts', 'lib/events/write-stat-events.ts', REPLAY],
    split: 'Each event type has one producer; the replay script writes fixtures only.',
  },
  team_event_snapshot_state: { writers: ['lib/events/write-team-events.ts'] },
  team_starter_state: { writers: ['lib/events/write-team-events.ts'] },
};
