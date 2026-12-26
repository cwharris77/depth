// Builds one game's evidence packet from nflverse rows. Every claim carries its operands and
// comparison games so it can be recomputed from the same source bytes.

import { createHash } from 'node:crypto';

import type { RareFact } from './rare-facts';

type Row = Record<string, string>;

export interface PacketSource {
  url: string;
  sha256: string;
  fetchedAt: string;
}

export interface PacketInput {
  gameId: string;
  games: Row[];
  teamWeeks: Row[];
  /** Turnovers per team from a second, independent box score. */
  boxScoreTurnovers: Record<string, number>;
  /** Left out when only one season of weekly stats was loaded. */
  rareFacts?: RareFact[];
  /** Adds the site and season highs. Off when replaying a packet frozen without them. */
  seasonExtras?: boolean;
  sources: PacketSource[];
}

export interface Claim {
  id: string;
  team: string;
  value: number | string | null;
  status: 'ok' | 'held';
  heldReason?: string;
  operands?: Record<string, number | null>;
  /** The starter had already started for another team that season. */
  startedElsewhere?: boolean;
  comparator?: { gameIds: string[]; values: (number | string | null)[] };
}

export type HighStat = 'points' | 'passing_yards' | 'rushing_yards' | 'sacks_suffered';

/** A count above, or below, every earlier game the team played that season. */
export interface SeasonHigh {
  team: string;
  stat: HighStat;
  value: number;
  extreme: 'most' | 'fewest';
  /** Games played, counting this one. */
  games: number;
}

export interface Packet {
  gameId: string;
  season: number;
  seasonType: string;
  week: number;
  gameday: string;
  home: string;
  away: string;
  score: Record<string, number>;
  claims: Claim[];
  teamRows: Record<string, Record<string, string | null>>;
  boxScoreTurnovers: Record<string, number>;
  missing: string[];
  rareFacts?: RareFact[];
  neutral?: boolean;
  highs?: SeasonHigh[];
  sources: PacketSource[];
  digest: string;
}

const num = (value: string | undefined): number | null =>
  value === undefined || value === '' || !Number.isFinite(Number(value)) ? null : Number(value);

const TURNOVER_COLUMNS = ['passing_interceptions', 'fumbles_lost_total'] as const;

function turnovers(row: Row | undefined): number | null {
  let total = 0;
  for (const column of TURNOVER_COLUMNS) {
    const count = num(row?.[column]);
    if (count === null) return null;
    total += count;
  }
  return total;
}

// An early-season high says little, so it takes this many earlier games.
export const MIN_EARLIER_GAMES = 5;
const HIGH_STATS: HighStat[] = ['points', 'passing_yards', 'rushing_yards', 'sacks_suffered'];

const points = (game: Row, team: string) =>
  num(game.home_team === team ? game.home_score : game.away_score);

const quarterback = (game: Row, team: string): string =>
  game.home_team === team ? game.home_qb_name : game.away_qb_name;

export function buildPacket(input: PacketInput): Packet {
  const { gameId, games, teamWeeks, boxScoreTurnovers, sources } = input;
  const game = games.find((row) => row.game_id === gameId);
  const homeScore = num(game?.home_score);
  const awayScore = num(game?.away_score);
  if (!game || homeScore === null || awayScore === null) {
    throw new Error(`no final score for ${gameId}`);
  }

  const teams = [game.away_team, game.home_team];
  const claims: Claim[] = [];
  const teamRows: Packet['teamRows'] = {};
  const missing: string[] = [];
  const highs: SeasonHigh[] = [];

  for (const team of teams) {
    const rowFor = (id: string) => teamWeeks.find((row) => row.game_id === id && row.team === team);
    const earlier = games
      .filter(
        (row) =>
          row.season === game.season &&
          row.game_type === game.game_type &&
          row.gameday < game.gameday &&
          (row.home_team === team || row.away_team === team)
      )
      .sort((a, b) => a.gameday.localeCompare(b.gameday));
    const gameIds = earlier.map((row) => row.game_id);

    const row = rowFor(gameId);
    teamRows[team] = Object.fromEntries(
      Object.entries(row ?? {}).map(([key, value]) => [key, value === '' ? null : value])
    );

    for (const stat of HIGH_STATS) {
      const read = (past: Row) =>
        stat === 'points' ? points(past, team) : num(rowFor(past.game_id)?.[stat]);
      const value = read(game);
      const before = earlier.map(read);
      if (value === null || before.length < MIN_EARLIER_GAMES) continue;
      // A gap could hide a higher count, so it rules the stat out.
      const counts = before.filter((count) => count !== null);
      if (counts.length !== before.length) continue;
      const extreme =
        value > Math.max(...counts) ? 'most' : value < Math.min(...counts) ? 'fewest' : null;
      if (extreme) highs.push({ team, stat, value, extreme, games: before.length + 1 });
    }

    const operands = Object.fromEntries(
      TURNOVER_COLUMNS.map((column) => [column, num(row?.[column])])
    );
    for (const [column, value] of Object.entries(operands)) {
      if (value === null) missing.push(`${team} ${column} ${gameId}`);
    }
    const total = turnovers(row);
    const boxScore = boxScoreTurnovers[team];
    const heldReason =
      total === null
        ? 'source count missing'
        : boxScore === undefined
          ? 'no box score to compare'
          : boxScore !== total
            ? `box score says ${boxScore}`
            : undefined;
    claims.push({
      id: `turnovers:${team}`,
      team,
      value: total,
      status: heldReason ? 'held' : 'ok',
      ...(heldReason ? { heldReason } : {}),
      operands,
      comparator: { gameIds, values: gameIds.map((id) => turnovers(rowFor(id))) },
    });

    const starter = quarterback(game, team);
    const starterId = game.home_team === team ? game.home_qb_id : game.away_qb_id;
    const startedElsewhere =
      input.seasonExtras &&
      Boolean(starterId) &&
      games.some(
        (row) =>
          row.season === game.season &&
          row.gameday < game.gameday &&
          ((row.home_qb_id === starterId && row.home_team !== team) ||
            (row.away_qb_id === starterId && row.away_team !== team))
      );
    claims.push({
      id: `starting_qb:${team}`,
      team,
      value: starter || null,
      status: starter ? 'ok' : 'held',
      ...(starter ? {} : { heldReason: 'no starter listed' }),
      ...(startedElsewhere ? { startedElsewhere } : {}),
      comparator: { gameIds, values: earlier.map((prior) => quarterback(prior, team) || null) },
    });
  }

  const held = (team: string) =>
    claims.some((claim) => claim.id === `turnovers:${team}` && claim.status === 'held');
  const rareFacts = input.rareFacts?.filter(
    ({ kind, team, stat }) =>
      !(kind === 'winner-turnovers' && held(team)) &&
      !(kind === 'winner-turnover-margin' && teams.some(held)) &&
      !(stat === 'takeaways' && teams.some((other) => other !== team && held(other)))
  );

  const content = {
    gameId,
    season: Number(game.season),
    seasonType: game.game_type,
    week: Number(game.week),
    gameday: game.gameday,
    home: game.home_team,
    away: game.away_team,
    score: { [game.away_team]: awayScore, [game.home_team]: homeScore },
    claims,
    teamRows,
    boxScoreTurnovers,
    missing,
    rareFacts,
    ...(input.seasonExtras ? { neutral: game.location === 'Neutral', highs } : {}),
  };
  // Hashes the facts alone: the source files also carry other games and feed content that
  // changes between fetches.
  const digest = createHash('sha256').update(JSON.stringify(content)).digest('hex');
  return { ...content, sources, digest };
}

/** The packet with the newest sources. An extended packet beats the original it was built from. */
export function latestPacket(versions: Packet[]): Packet | undefined {
  const order = (a: Packet, b: Packet) =>
    a.sources[0].fetchedAt.localeCompare(b.sources[0].fetchedAt) ||
    Number(a.highs !== undefined) - Number(b.highs !== undefined);
  const [latest, next] = [...versions].sort((a, b) => order(b, a));
  if (latest && next && order(latest, next) === 0) {
    throw new Error(`two packets for ${latest.gameId} have the same sources`);
  }
  return latest;
}
