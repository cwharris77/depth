// One season's team-games and final scores -> per-game scoring ranks and "signals": measured
// gaps between what a comparison group would suggest and what a team did. Pure: no fetch,
// no DB, no filesystem.
//
// A signal carries numbers and ids only. It never states why a gap exists; the reader
// words it.
//
// `score` is how unusual the gap is. For `record-vs-scoring` it is the binomial z of actual
// against Pythagorean wins. For every other kind it is the distance of the team's gap from
// the league mean of that gap, in population standard deviations (`profile-mismatch`
// measures its gap against the standard deviation of win percentage). A signal below
// `MIN_SIGNAL_SCORE` is dropped.
//
// Every measure covers the same games: regular-season stat rows, with scores joined by game
// id. A final score can be published before its stat row, so the season is read only up to
// the week before the first scored game that lacks one. A stat row without a final score
// omits the signals that depend on records.

import { MIN_RANK_GAMES, RECENT_WINDOW, type TeamGameRow, type TeamLine } from './team-seasons';

export const MIN_SIGNAL_SCORE = 1.5;
const PYTHAGOREAN_EXPONENT = 2.37;
const TIER_SIZE = 5;
const TURNOVER_TIER_SIZE = 3;
const LOPSIDED_SPREAD = 20;
const ONE_SCORE_MARGIN = 8;
const MIN_ONE_SCORE_GAMES = 4;
const BIG_MOVE_PLACES = 10;
const MIN_STREAK = 4;

export type SignalKind =
  | 'big-move'
  | 'lopsided'
  | 'one-score'
  | 'profile-mismatch'
  | 'record-vs-scoring'
  | 'streak'
  | 'trajectory'
  | 'turnover-extreme';

export type SignalFamily = 'early-season' | 'league' | 'prior-season';

export interface TeamSignal {
  comparison: Record<string, number | string>;
  /** Metric ids the signal is built from. */
  evidence: string[];
  family: SignalFamily;
  games: number;
  kind: SignalKind;
  score: number;
  values: Record<string, number>;
}

export interface TeamResult {
  points_against: number;
  points_for: number;
  week: number;
}

export interface TeamScoring {
  games: number;
  points_allowed_per_game: number;
  points_allowed_rank?: number;
  points_allowed_rank_tied?: 1;
  points_per_game: number;
  points_rank?: number;
  points_rank_tied?: 1;
  ranked_teams?: number;
  /** Regular-season games with final scores, in week order. */
  results?: TeamResult[];
  turnover_margin_per_game?: number;
  turnover_margin_rank?: number;
  turnover_margin_rank_tied?: 1;
}

export interface TeamSignalResult {
  scoring?: TeamScoring;
  signals: TeamSignal[];
}

export interface ScoredGame {
  game_id: string;
  season: number;
  game_type: string;
  week: number | null;
  home_team_id: string;
  away_team_id: string;
  home_score: number | null;
  away_score: number | null;
}

export interface SeasonInput {
  /** One season's team-games. */
  rows: readonly TeamGameRow[];
  /** The schedule with final scores; other seasons are ignored. */
  games: readonly ScoredGame[];
}

// --- Units ------------------------------------------------------------------------------

const UNITS = [
  'points_scored',
  'points_allowed',
  'turnover_margin',
  'offensive_epa',
  'defensive_epa',
] as const;

type Unit = (typeof UNITS)[number];
type Metric = Unit | 'win_pct';

/**
 * Units a reader can check against scores and turnovers. `lopsided` and the weak link rank
 * only these, and a mismatch on one of them wins over an EPA mismatch.
 */
const SCORE_UNITS: readonly Unit[] = ['points_scored', 'points_allowed', 'turnover_margin'];

const LOWER_IS_BETTER: ReadonlySet<Metric> = new Set<Metric>(['points_allowed', 'defensive_epa']);

const EVIDENCE_ID: Record<Metric, string> = {
  defensive_epa: 'def-epa',
  offensive_epa: 'off-epa',
  points_allowed: 'points-against',
  points_scored: 'points-for',
  turnover_margin: 'to-margin',
  win_pct: 'record',
};

const GIVEAWAY_FIELDS = [
  'passing_interceptions',
  'sack_fumbles_lost',
  'rushing_fumbles_lost',
  'receiving_fumbles_lost',
] as const;

const EPA_FIELDS = ['passing_epa', 'rushing_epa'] as const;

// --- Team profiles ----------------------------------------------------------------------

interface Played {
  pf: number;
  pa: number;
  week: number;
}

interface Record3 {
  wins: number;
  losses: number;
  ties: number;
}

interface Profile {
  played: Played[];
  record: Record3;
  values: Partial<Record<Metric, number>>;
  turnoverMargin?: number;
}

interface League {
  season: number;
  profiles: Map<string, Profile>;
  /** Teams with enough games to be compared. */
  ranked: string[];
  /** False when a stat row has no final score. */
  complete: boolean;
}

function recordOf(games: readonly Played[]): Record3 {
  return {
    wins: games.filter((game) => game.pf > game.pa).length,
    losses: games.filter((game) => game.pf < game.pa).length,
    ties: games.filter((game) => game.pf === game.pa).length,
  };
}

function prefixed(prefix: string, record: Record3): Record<string, number> {
  return Object.fromEntries(Object.entries(record).map(([key, value]) => [prefix + key, value]));
}

function winPct({ wins, losses, ties }: Record3): number {
  return (wins + ties / 2) / (wins + losses + ties);
}

function sum(values: readonly number[]): number {
  return values.reduce((total, value) => total + value, 0);
}

/** The total of `fields` over every line, or null when any line lacks any of them. */
function lineTotal(
  lines: readonly (TeamLine | undefined)[],
  fields: readonly (keyof TeamLine)[]
): number | null {
  let total = 0;
  for (const line of lines) {
    for (const field of fields) {
      const value = line?.[field];
      if (value === undefined) return null;
      total += value;
    }
  }
  return total;
}

function buildLeague({ rows, games }: SeasonInput): League {
  const season = rows[0]?.season ?? 0;
  const schedule = new Map(
    games
      .filter((game) => game.season === season && game.game_type === 'REG')
      .map((game) => [game.game_id, game])
  );
  const regular = rows.filter((row) => row.season_type === 'REG');
  // A row without a final score is checked across every week, including ones cut below.
  const complete = regular.every((row) => {
    const game = schedule.get(row.game_id);
    return !!game && game.home_score !== null && game.away_score !== null;
  });

  const teams = new Set(regular.map((row) => row.team));
  const paired = new Set(regular.map((row) => `${row.game_id}\u0000${row.team}`));
  let cutoff = Infinity;
  for (const game of schedule.values()) {
    if (game.week === null || game.home_score === null || game.away_score === null) continue;
    for (const team of [game.home_team_id, game.away_team_id]) {
      if (teams.has(team) && !paired.has(`${game.game_id}\u0000${team}`)) {
        cutoff = Math.min(cutoff, game.week);
      }
    }
  }

  const rowsByTeam = new Map<string, TeamGameRow[]>();
  for (const row of regular) {
    if (row.week >= cutoff) continue;
    const list = rowsByTeam.get(row.team) ?? [];
    list.push(row);
    rowsByTeam.set(row.team, list);
  }

  const profiles = new Map<string, Profile>();
  for (const team of [...rowsByTeam.keys()].sort()) {
    const teamRows = (rowsByTeam.get(team) ?? []).sort(
      (left, right) => left.week - right.week || left.game_id.localeCompare(right.game_id)
    );
    const played: Played[] = [];
    for (const row of teamRows) {
      const game = schedule.get(row.game_id);
      if (!game || game.home_score === null || game.away_score === null) continue;
      const home = game.home_team_id === team;
      played.push({
        pf: home ? game.home_score : game.away_score,
        pa: home ? game.away_score : game.home_score,
        week: row.week,
      });
    }
    if (!played.length) continue;

    const record = recordOf(played);
    const profile: Profile = {
      played,
      record,
      values: {
        points_scored: sum(played.map((game) => game.pf)) / played.length,
        points_allowed: sum(played.map((game) => game.pa)) / played.length,
        win_pct: winPct(record),
      },
    };
    const offense = teamRows.map((row) => row.offense);
    const allowed = teamRows.map((row) => row.allowed);
    const given = lineTotal(offense, GIVEAWAY_FIELDS);
    const taken = lineTotal(allowed, GIVEAWAY_FIELDS);
    if (given !== null && taken !== null) {
      profile.turnoverMargin = taken - given;
      profile.values.turnover_margin = (taken - given) / teamRows.length;
    }
    const offensiveEpa = lineTotal(offense, EPA_FIELDS);
    if (offensiveEpa !== null) profile.values.offensive_epa = offensiveEpa / teamRows.length;
    const defensiveEpa = lineTotal(allowed, EPA_FIELDS);
    if (defensiveEpa !== null) profile.values.defensive_epa = defensiveEpa / teamRows.length;
    profiles.set(team, profile);
  }

  const ranked = [...profiles]
    .filter(([, profile]) => profile.played.length >= MIN_RANK_GAMES)
    .map(([team]) => team);
  return { season, profiles, ranked, complete };
}

interface Standing {
  value: number;
  /** 1 is best; ties share a rank. */
  rank: number;
  /** 1 is worst; ties share a rank. */
  fromBottom: number;
  /** True when another team has the same value. */
  tied: boolean;
  of: number;
}

function standings(league: League, metric: Metric): Map<string, Standing> {
  const entries = league.ranked.flatMap((team) => {
    const value = league.profiles.get(team)?.values[metric];
    return value === undefined ? [] : [{ team, value }];
  });
  const sign = LOWER_IS_BETTER.has(metric) ? -1 : 1;
  return new Map(
    entries.map(({ team, value }) => [
      team,
      {
        value,
        rank: 1 + entries.filter((other) => sign * other.value > sign * value).length,
        fromBottom: 1 + entries.filter((other) => sign * other.value < sign * value).length,
        tied: entries.some((other) => other.team !== team && other.value === value),
        of: entries.length,
      },
    ])
  );
}

type Tables = Record<Metric, Map<string, Standing>>;

function profileOf(league: League, team: string): Profile {
  const profile = league.profiles.get(team);
  if (!profile) throw new Error(`no season profile for ${team}`);
  return profile;
}

// --- Scoring ----------------------------------------------------------------------------

function deviation(values: readonly number[]): { mean: number; sd: number } {
  if (!values.length) return { mean: 0, sd: 0 };
  const mean = sum(values) / values.length;
  return { mean, sd: Math.sqrt(sum(values.map((v) => (v - mean) ** 2)) / values.length) };
}

/** Distance from the mean in standard deviations; 0 when the league does not vary. */
function zScore(value: number, population: readonly number[]): number {
  const { mean, sd } = deviation(population);
  return sd > 1e-9 ? Math.abs(value - mean) / sd : 0;
}

// --- Signals ----------------------------------------------------------------------------

type Candidate = Omit<TeamSignal, 'games'> & { games: number; team: string };

function profileMismatches(league: League, tables: Tables): Candidate[] {
  const winPcts = league.ranked.map((team) => winPct(profileOf(league, team).record));
  const { sd } = deviation(winPcts);
  if (sd <= 1e-9) return [];

  const out: Candidate[] = [];
  for (const unit of UNITS) {
    const table = tables[unit];
    for (const [team, standing] of table) {
      if (standing.of < TIER_SIZE * 2) continue;
      const tier =
        standing.rank <= TIER_SIZE ? 'top' : standing.fromBottom <= TIER_SIZE ? 'bottom' : null;
      if (!tier) continue;
      const members = [...table].filter(([, other]) =>
        tier === 'top' ? other.rank <= TIER_SIZE : other.fromBottom <= TIER_SIZE
      );
      const others = members.filter(([member]) => member !== team);
      if (!others.length) continue;
      const combined: Record3 = { wins: 0, losses: 0, ties: 0 };
      for (const [member] of others) {
        const { record } = profileOf(league, member);
        combined.wins += record.wins;
        combined.losses += record.losses;
        combined.ties += record.ties;
      }
      const profile = profileOf(league, team);
      const pct = winPct(profile.record);
      const gap = pct - winPct(combined);
      // A mismatch runs against the tier: a strong unit that loses, a weak one that wins.
      if (tier === 'top' ? gap >= 0 : gap <= 0) continue;

      const weakest = SCORE_UNITS.filter((other) => other !== unit)
        .flatMap((other) => {
          const found = tables[other].get(team);
          return found ? [{ unit: other, ...found }] : [];
        })
        .sort((left, right) => right.rank - left.rank)[0];

      out.push({
        team,
        kind: 'profile-mismatch',
        family: 'league',
        score: Math.abs(gap) / sd,
        games: profile.played.length,
        values: {
          ...profile.record,
          rank: standing.rank,
          tier_losses: combined.losses,
          tier_ties: combined.ties,
          tier_wins: combined.wins,
          value: standing.value,
          win_pct: pct,
          ...(weakest ? { weak_link_rank: weakest.rank, weak_link_value: weakest.value } : {}),
        },
        comparison: {
          tier,
          tier_size: members.length,
          unit,
          ...(weakest ? { weak_link_unit: weakest.unit } : {}),
        },
        evidence: [EVIDENCE_ID[unit], 'record', ...(weakest ? [EVIDENCE_ID[weakest.unit]] : [])],
      });
    }
  }
  return onePerTeam(out);
}

/** A team's highest-scoring mismatch, taking an EPA unit only when it has no other. */
function onePerTeam(mismatches: readonly Candidate[]): Candidate[] {
  const plain = (candidate: Candidate) =>
    Number(SCORE_UNITS.includes(candidate.comparison.unit as Unit));
  const best = new Map<string, Candidate>();
  for (const candidate of mismatches) {
    if (candidate.score < MIN_SIGNAL_SCORE) continue;
    const held = best.get(candidate.team);
    const better =
      !held ||
      plain(candidate) > plain(held) ||
      (plain(candidate) === plain(held) && candidate.score > held.score);
    if (better) best.set(candidate.team, candidate);
  }
  return [...best.values()];
}

function recordVsScoring(league: League): Candidate[] {
  return league.ranked.flatMap((team) => {
    const { played, record } = profileOf(league, team);
    const scored = sum(played.map((game) => game.pf));
    const allowed = sum(played.map((game) => game.pa));
    const denominator = scored ** PYTHAGOREAN_EXPONENT + allowed ** PYTHAGOREAN_EXPONENT;
    if (denominator <= 0) return [];
    const p = scored ** PYTHAGOREAN_EXPONENT / denominator;
    const sd = Math.sqrt(played.length * p * (1 - p));
    if (sd <= 0) return [];
    const expected = p * played.length;
    return [
      {
        team,
        kind: 'record-vs-scoring' as const,
        family: 'league' as const,
        score: Math.abs(record.wins + record.ties / 2 - expected) / sd,
        games: played.length,
        values: {
          ...record,
          expected_wins: expected,
          points_against: allowed,
          points_for: scored,
        },
        comparison: { exponent: PYTHAGOREAN_EXPONENT },
        evidence: ['record', 'points-for', 'points-against'],
      },
    ];
  });
}

function lopsided(league: League, tables: Tables): Candidate[] {
  const spreads = league.ranked.flatMap((team) => {
    const units = SCORE_UNITS.flatMap((unit) => {
      const found = tables[unit].get(team);
      return found ? [{ unit, ...found }] : [];
    }).sort((left, right) => left.rank - right.rank);
    if (units.length < 2) return [];
    const best = units[0];
    const worst = units[units.length - 1];
    return [{ team, best, worst, spread: worst.rank - best.rank }];
  });
  const population = spreads.map((entry) => entry.spread);
  return spreads
    .filter((entry) => entry.spread >= LOPSIDED_SPREAD)
    .map(({ team, best, worst, spread }) => ({
      team,
      kind: 'lopsided',
      family: 'league',
      score: zScore(spread, population),
      games: profileOf(league, team).played.length,
      values: {
        best_rank: best.rank,
        best_value: best.value,
        worst_rank: worst.rank,
        worst_value: worst.value,
      },
      comparison: { best_unit: best.unit, worst_unit: worst.unit },
      evidence: [EVIDENCE_ID[best.unit], EVIDENCE_ID[worst.unit]],
    }));
}

function oneScore(league: League): Candidate[] {
  const entries = league.ranked.flatMap((team) => {
    const profile = profileOf(league, team);
    const close = profile.played.filter((game) => Math.abs(game.pf - game.pa) <= ONE_SCORE_MARGIN);
    if (close.length < MIN_ONE_SCORE_GAMES) return [];
    const record = recordOf(close);
    const overall = profile.record;
    return [{ team, record, overall, games: close.length, gap: winPct(record) - winPct(overall) }];
  });
  const population = entries.map((entry) => entry.gap);
  return entries.map(({ team, record, overall, games, gap }) => ({
    team,
    kind: 'one-score',
    family: 'league',
    score: zScore(gap, population),
    games,
    values: {
      ...record,
      overall_losses: overall.losses,
      overall_ties: overall.ties,
      overall_win_pct: winPct(overall),
      overall_wins: overall.wins,
      win_pct: winPct(record),
    },
    comparison: { margin: ONE_SCORE_MARGIN },
    evidence: ['one-score', 'record'],
  }));
}

function turnoverExtremes(league: League, tables: Tables): Candidate[] {
  const table = tables['turnover_margin'];
  const population = [...table.values()].map((standing) => standing.value);
  return [...table].flatMap(([team, standing]) => {
    if (standing.of < TURNOVER_TIER_SIZE * 2) return [];
    const tier =
      standing.rank <= TURNOVER_TIER_SIZE
        ? 'top'
        : standing.fromBottom <= TURNOVER_TIER_SIZE
          ? 'bottom'
          : null;
    if (!tier) return [];
    const profile = profileOf(league, team);
    return [
      {
        team,
        kind: 'turnover-extreme' as const,
        family: 'league' as const,
        score: zScore(standing.value, population),
        games: profile.played.length,
        values: {
          margin: profile.turnoverMargin ?? 0,
          per_game: standing.value,
          rank: standing.rank,
        },
        comparison: { tier, unit: 'turnover_margin' },
        evidence: [EVIDENCE_ID.turnover_margin],
      },
    ];
  });
}

/** The largest qualifying rank move per team, across record and unit ranks. */
function bigMoves(league: League, tables: Tables, prior: League): Candidate[] {
  const best = new Map<string, { places: number; candidate: Candidate }>();
  const recordsComparable = league.complete && prior.complete;
  const metrics: Metric[] = recordsComparable ? ['win_pct', ...UNITS] : [...UNITS];
  for (const metric of metrics) {
    const before = standings(prior, metric);
    const moves = [...tables[metric]].flatMap(([team, now]) => {
      const then = before.get(team);
      return then ? [{ team, now, then, move: then.rank - now.rank }] : [];
    });
    const population = moves.map((entry) => entry.move);
    for (const { team, now, then, move } of moves) {
      const places = Math.abs(move);
      if (places < BIG_MOVE_PLACES) continue;
      const score = zScore(move, population);
      if (score < MIN_SIGNAL_SCORE) continue;
      const held = best.get(team);
      if (
        held &&
        (held.places > places || (held.places === places && held.candidate.score >= score))
      )
        continue;
      best.set(team, {
        places,
        candidate: {
          team,
          kind: 'big-move',
          family: 'prior-season',
          score,
          games: profileOf(league, team).played.length,
          values: {
            prior_rank: then.rank,
            prior_tied: then.tied ? 1 : 0,
            prior_value: then.value,
            rank: now.rank,
            tied: now.tied ? 1 : 0,
            value: now.value,
            ...(metric === 'win_pct' && {
              ...profileOf(league, team).record,
              ...prefixed('prior_', profileOf(prior, team).record),
            }),
          },
          comparison: { metric, prior_season: prior.season },
          evidence: [EVIDENCE_ID[metric]],
        },
      });
    }
  }
  return [...best.values()].map((entry) => entry.candidate);
}

/** The last `RECENT_WINDOW` games against everything before them. */
function trajectories(league: League): Candidate[] {
  const pointDiff = (games: readonly Played[]) =>
    sum(games.map((game) => game.pf - game.pa)) / games.length;
  const entries = league.ranked.flatMap((team) => {
    const { played } = profileOf(league, team);
    const early = played.slice(0, -RECENT_WINDOW);
    if (early.length < MIN_RANK_GAMES) return [];
    const recent = played.slice(-RECENT_WINDOW);
    return [{ team, early, recent, change: pointDiff(recent) - pointDiff(early) }];
  });
  const population = entries.map((entry) => entry.change);
  return entries.map(({ team, early, recent, change }) => {
    const before = recordOf(early);
    const after = recordOf(recent);
    return {
      team,
      kind: 'trajectory',
      family: 'early-season',
      score: zScore(change, population),
      games: early.length + recent.length,
      values: {
        early_losses: before.losses,
        early_point_diff_per_game: pointDiff(early),
        early_ties: before.ties,
        early_wins: before.wins,
        recent_losses: after.losses,
        recent_point_diff_per_game: pointDiff(recent),
        recent_ties: after.ties,
        recent_wins: after.wins,
      },
      comparison: { recent_games: RECENT_WINDOW },
      evidence: ['record', 'diff'],
    };
  });
}

/** A tie ends a run: it counts as neither a win nor a loss. */
function streaks(league: League): Candidate[] {
  const entries = league.ranked.map((team) => {
    const { played } = profileOf(league, team);
    const outcome = (game: Played) => Math.sign(game.pf - game.pa);
    const latest = outcome(played[played.length - 1]);
    let length = 0;
    while (latest !== 0 && length < played.length) {
      if (outcome(played[played.length - 1 - length]) !== latest) break;
      length++;
    }
    return { team, length, result: latest > 0 ? 'win' : 'loss' };
  });
  const population = entries.map((entry) => entry.length);
  return entries
    .filter((entry) => entry.length >= MIN_STREAK)
    .map(({ team, length, result }) => ({
      team,
      kind: 'streak',
      family: 'early-season',
      score: zScore(length, population),
      games: profileOf(league, team).played.length,
      values: { length },
      comparison: { result },
      evidence: ['streak'],
    }));
}

// --- Output -----------------------------------------------------------------------------

function round(value: number): number {
  return Math.round(value * 10000) / 10000;
}

function sorted<T>(object: Record<string, T>): Record<string, T> {
  return Object.fromEntries(Object.entries(object).sort(([a], [b]) => a.localeCompare(b)));
}

function toSignal(candidate: Candidate): TeamSignal {
  const values = Object.fromEntries(
    Object.entries(candidate.values).map(([key, value]) => [key, round(value)])
  );
  return {
    comparison: sorted(candidate.comparison),
    evidence: candidate.evidence,
    family: candidate.family,
    games: candidate.games,
    kind: candidate.kind,
    score: round(candidate.score),
    values: sorted(values),
  };
}

function scoringFor(league: League, tables: Tables) {
  return (team: string): TeamScoring => {
    const { played, values } = profileOf(league, team);
    const scored = tables['points_scored'].get(team);
    const allowed = tables['points_allowed'].get(team);
    const turnovers = tables['turnover_margin'].get(team);
    const results = [...played]
      .sort((left, right) => left.week - right.week)
      .map((game) => ({ points_against: game.pa, points_for: game.pf, week: game.week }));
    return {
      games: played.length,
      points_allowed_per_game: round(values.points_allowed ?? 0),
      ...(allowed ? { points_allowed_rank: allowed.rank } : {}),
      ...(allowed?.tied ? { points_allowed_rank_tied: 1 as const } : {}),
      points_per_game: round(values.points_scored ?? 0),
      ...(scored ? { points_rank: scored.rank, ranked_teams: scored.of } : {}),
      ...(scored?.tied ? { points_rank_tied: 1 as const } : {}),
      ...(results.length ? { results } : {}),
      ...(values.turnover_margin !== undefined
        ? { turnover_margin_per_game: round(values.turnover_margin) }
        : {}),
      ...(turnovers ? { turnover_margin_rank: turnovers.rank } : {}),
      ...(turnovers?.tied ? { turnover_margin_rank_tied: 1 as const } : {}),
    };
  };
}

/** Scoring ranks and signals for every team in one season, highest score first. */
export function computeSeasonSignals(
  input: SeasonInput & { prior?: SeasonInput }
): Map<string, TeamSignalResult> {
  const league = buildLeague(input);
  const tables = Object.fromEntries(
    (['win_pct', ...UNITS] as const).map((metric) => [metric, standings(league, metric)])
  ) as Tables;
  const candidates = [
    ...lopsided(league, tables),
    ...turnoverExtremes(league, tables),
    ...(input.prior ? bigMoves(league, tables, buildLeague(input.prior)) : []),
    ...(league.complete
      ? [
          ...profileMismatches(league, tables),
          ...recordVsScoring(league),
          ...oneScore(league),
          ...trajectories(league),
          ...streaks(league),
        ]
      : []),
  ].filter((candidate) => candidate.score >= MIN_SIGNAL_SCORE);

  const scoring = scoringFor(league, tables);
  return new Map(
    [...league.profiles.keys()].map((team) => {
      const signals = candidates
        .filter((candidate) => candidate.team === team)
        .map(toSignal)
        .sort(
          (left, right) =>
            right.score - left.score ||
            left.kind.localeCompare(right.kind) ||
            JSON.stringify(left.comparison).localeCompare(JSON.stringify(right.comparison))
        );
      return [team, { scoring: scoring(team), signals }];
    })
  );
}
