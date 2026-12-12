// Measured differences between a team's season and its previous one: who started at
// quarterback, how the starter's passing compares with his own previous season, and which of
// the previous season's leaders has no game for the team this season. Pure: no fetch, no
// filesystem. A factor states numbers only; readers decide which ones are large enough to show.

import type { ScoredGame } from './team-signals';
import type { StarterRow } from './team-starters';
import type { UsageRow } from './team-usage';

export const STARTER_COMPARISON_MIN_ATTEMPTS = 100;
const LEADER_STATS = ['rushing_yards', 'receiving_yards', 'def_sacks'] as const;
type LeaderStat = (typeof LEADER_STATS)[number];

export interface FactorPlayer {
  espn_id: string;
  name: string;
}

export type TeamFactor =
  | {
      kind: 'qb-starts';
      player: FactorPlayer;
      values: {
        losses: number;
        opponent_losses: number;
        opponent_ties: number;
        opponent_wins: number;
        starts: number;
        ties: number;
        wins: number;
      };
      weeks: number[];
    }
  | { kind: 'prior-starter'; player: FactorPlayer; values: { prior_starts: number } }
  | {
      kind: 'starter-change';
      player: FactorPlayer;
      values: {
        attempts: number;
        interceptions: number;
        prior_attempts: number;
        prior_interceptions: number;
        prior_rating: number;
        prior_touchdowns: number;
        rating: number;
        touchdowns: number;
      };
    }
  | {
      kind: 'absent-leader';
      player: FactorPlayer;
      stat: LeaderStat;
      values: { prior_value: number };
    };

export interface FactorInput {
  season: number;
  usage: readonly UsageRow[];
  prior?: readonly UsageRow[];
  /** Play-by-play starters; they override the most-attempts rule for their game. */
  starters?: readonly StarterRow[];
  priorStarters?: readonly StarterRow[];
  games: readonly ScoredGame[];
}

const clamp = (value: number) => Math.min(Math.max(value, 0), 2.375);
const round1 = (value: number) => Math.round(value * 10) / 10;

export function passerRating(line: {
  attempts: number;
  completions: number;
  yards: number;
  touchdowns: number;
  interceptions: number;
}): number {
  const { attempts, completions, yards, touchdowns, interceptions } = line;
  if (attempts <= 0) return 0;
  const a = clamp((completions / attempts - 0.3) * 5);
  const b = clamp((yards / attempts - 3) * 0.25);
  const c = clamp((touchdowns / attempts) * 20);
  const d = clamp(2.375 - (interceptions / attempts) * 25);
  return round1(((a + b + c + d) / 6) * 100);
}

interface Start {
  player: FactorPlayer;
  week: number;
}

/**
 * Per team, the starter of each week that has one: the play-by-play starter, else the passer
 * with the most attempts when exactly one has that many.
 */
function startsByTeam(
  usage: readonly UsageRow[],
  starterRows: readonly StarterRow[]
): Map<string, Start[]> {
  const gameKey = (row: { team: string; week: number }) => `${row.team}\u0000${row.week}`;
  const byGame = new Map<string, UsageRow[]>();
  // Usage rows carry full names; play-by-play abbreviates them.
  const names = new Map<string, string>();
  for (const row of usage) {
    if (row.name) names.set(row.player_id, row.name);
    if (!(row.stats.attempts && row.stats.attempts > 0)) continue;
    byGame.set(gameKey(row), [...(byGame.get(gameKey(row)) ?? []), row]);
  }
  const starterByGame = new Map<string, { team: string; start: Start }>();
  for (const [key, rows] of byGame) {
    const top = Math.max(...rows.map((row) => row.stats.attempts ?? 0));
    const leaders = rows.filter((row) => row.stats.attempts === top);
    if (leaders.length !== 1) continue;
    const [{ player_id, name, team, week }] = leaders;
    starterByGame.set(key, { team, start: { player: { espn_id: player_id, name }, week } });
  }
  for (const { player_id, name, team, week } of starterRows) {
    const player = { espn_id: player_id, name: names.get(player_id) ?? name };
    starterByGame.set(gameKey({ team, week }), { team, start: { player, week } });
  }
  const out = new Map<string, Start[]>();
  for (const { team, start } of starterByGame.values()) {
    out.set(team, [...(out.get(team) ?? []), start]);
  }
  for (const list of out.values()) list.sort((left, right) => left.week - right.week);
  return out;
}

/** Players by starts, most first; ties go to the earlier first start. */
function starters(starts: readonly Start[]): { player: FactorPlayer; weeks: number[] }[] {
  const byPlayer = new Map<string, { player: FactorPlayer; weeks: number[] }>();
  for (const start of starts) {
    const entry = byPlayer.get(start.player.espn_id) ?? { player: start.player, weeks: [] };
    entry.weeks.push(start.week);
    byPlayer.set(start.player.espn_id, entry);
  }
  return [...byPlayer.values()].sort(
    (left, right) => right.weeks.length - left.weeks.length || left.weeks[0] - right.weeks[0]
  );
}

interface Result {
  wins: number;
  losses: number;
  ties: number;
}

function regularSeason(games: readonly ScoredGame[], season: number): ScoredGame[] {
  return games.filter(
    (game) =>
      game.season === season &&
      game.game_type === 'REG' &&
      game.week !== null &&
      game.home_score !== null &&
      game.away_score !== null
  );
}

function teamRecords(games: readonly ScoredGame[]): Map<string, Result> {
  const out = new Map<string, Result>();
  const add = (team: string, own: number, other: number) => {
    const record = out.get(team) ?? { wins: 0, losses: 0, ties: 0 };
    if (own > other) record.wins++;
    else if (own < other) record.losses++;
    else record.ties++;
    out.set(team, record);
  };
  for (const game of games) {
    add(game.home_team_id, game.home_score ?? 0, game.away_score ?? 0);
    add(game.away_team_id, game.away_score ?? 0, game.home_score ?? 0);
  }
  return out;
}

function passingTotals(rows: readonly UsageRow[], playerId: string) {
  const own = rows.filter((row) => row.player_id === playerId);
  const sum = (field: keyof UsageRow['stats']) =>
    own.reduce((total, row) => total + (row.stats[field] ?? 0), 0);
  return {
    attempts: sum('attempts'),
    completions: sum('completions'),
    yards: sum('passing_yards'),
    touchdowns: sum('passing_tds'),
    interceptions: sum('passing_interceptions'),
  };
}

function leader(rows: readonly UsageRow[], team: string, stat: LeaderStat) {
  const totals = new Map<string, { player: FactorPlayer; value: number }>();
  for (const row of rows) {
    if (row.team !== team || row.stats[stat] === undefined) continue;
    const entry = totals.get(row.player_id) ?? {
      player: { espn_id: row.player_id, name: row.name },
      value: 0,
    };
    entry.value += row.stats[stat] ?? 0;
    totals.set(row.player_id, entry);
  }
  const ranked = [...totals.values()].sort((left, right) => right.value - left.value);
  if (!ranked.length || ranked[0].value <= 0) return null;
  if (ranked[1] && ranked[1].value === ranked[0].value) return null;
  return ranked[0];
}

export function computeSeasonFactors(input: FactorInput): Map<string, TeamFactor[]> {
  const {
    season,
    usage,
    prior = [],
    starters: starterRows = [],
    priorStarters = [],
    games,
  } = input;
  const seasonGames = regularSeason(games, season);
  const records = teamRecords(seasonGames);
  const startsNow = startsByTeam(usage, starterRows);
  const startsBefore = startsByTeam(prior, priorStarters);
  const teams = new Set([...usage, ...prior].map((row) => row.team));
  const out = new Map<string, TeamFactor[]>();

  for (const team of [...teams].sort()) {
    const factors: TeamFactor[] = [];
    const now = starters(startsNow.get(team) ?? []);

    for (const { player, weeks } of now) {
      const result: Result = { wins: 0, losses: 0, ties: 0 };
      const opponents: Result = { wins: 0, losses: 0, ties: 0 };
      for (const week of weeks) {
        const game = seasonGames.find(
          (candidate) =>
            candidate.week === week &&
            (candidate.home_team_id === team || candidate.away_team_id === team)
        );
        if (!game) continue;
        const home = game.home_team_id === team;
        const own = (home ? game.home_score : game.away_score) ?? 0;
        const other = (home ? game.away_score : game.home_score) ?? 0;
        if (own > other) result.wins++;
        else if (own < other) result.losses++;
        else result.ties++;
        const opponent = records.get(home ? game.away_team_id : game.home_team_id);
        if (opponent) {
          opponents.wins += opponent.wins;
          opponents.losses += opponent.losses;
          opponents.ties += opponent.ties;
        }
      }
      factors.push({
        kind: 'qb-starts',
        player,
        values: {
          losses: result.losses,
          opponent_losses: opponents.losses,
          opponent_ties: opponents.ties,
          opponent_wins: opponents.wins,
          starts: weeks.length,
          ties: result.ties,
          wins: result.wins,
        },
        weeks,
      });
    }

    const [priorStarter] = starters(startsBefore.get(team) ?? []);
    if (
      priorStarter &&
      !now.some((entry) => entry.player.espn_id === priorStarter.player.espn_id)
    ) {
      factors.push({
        kind: 'prior-starter',
        player: priorStarter.player,
        values: { prior_starts: priorStarter.weeks.length },
      });
    }

    const [starter] = now;
    if (starter) {
      const current = passingTotals(
        usage.filter((row) => row.team === team),
        starter.player.espn_id
      );
      const before = passingTotals(prior, starter.player.espn_id);
      if (
        current.attempts >= STARTER_COMPARISON_MIN_ATTEMPTS &&
        before.attempts >= STARTER_COMPARISON_MIN_ATTEMPTS
      ) {
        factors.push({
          kind: 'starter-change',
          player: starter.player,
          values: {
            attempts: current.attempts,
            interceptions: current.interceptions,
            prior_attempts: before.attempts,
            prior_interceptions: before.interceptions,
            prior_rating: passerRating(before),
            prior_touchdowns: before.touchdowns,
            rating: passerRating(current),
            touchdowns: current.touchdowns,
          },
        });
      }
    }

    for (const stat of LEADER_STATS) {
      const top = leader(prior, team, stat);
      if (!top) continue;
      const played = usage.some((row) => row.team === team && row.player_id === top.player.espn_id);
      if (!played) {
        factors.push({
          kind: 'absent-leader',
          player: top.player,
          stat,
          values: { prior_value: top.value },
        });
      }
    }

    if (factors.length) out.set(team, factors);
  }
  return out;
}
