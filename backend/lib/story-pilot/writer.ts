// Turns a packet into citable facts and checks a model draft against them. The checks are
// lexical: they catch invented numbers, names and causes, not a swapped direction or negation.

import { LEAGUE } from '@/lib/teams/league';

import { nickname } from './nickname';
import { MIN_EARLIER_GAMES, type Claim, type HighStat, type Packet } from './packet';
import { roundOf, weekName, whenPlayed } from './rounds';
import { factText } from './story';

export interface Fact {
  id: string;
  text: string;
}

export interface Draft {
  decision: 'publish' | 'skip';
  headline: string;
  sentences: { text: string; facts: string[] }[];
}

const STATS: [column: string, label: string][] = [
  ['passing_yards', 'passing yards'],
  ['rushing_yards', 'rushing yards'],
  ['attempts', 'pass attempts'],
  ['carries', 'carries'],
  ['sacks_suffered', 'sacks taken'],
];

const VERBS: Record<string, string> = {
  turnovers: 'turned the ball over more than',
  passing_yards: 'had more passing yards than',
  rushing_yards: 'had more rushing yards than',
  attempts: 'threw more passes than',
  carries: 'had more carries than',
  sacks_suffered: 'were sacked more often than',
};

/** States who had more of each stat, so a writer never has to compare two numbers itself. */
function comparisons(packet: Packet): Fact[] {
  const { home, away, teamRows, claims } = packet;
  const turnovers = (team: string) =>
    claims.find((c) => c.id === `turnovers:${team}` && c.status === 'ok')?.value;
  const read = (column: string, team: string) => {
    const value = column === 'turnovers' ? turnovers(team) : teamRows[team]?.[column];
    return value === null || value === undefined ? null : Number(value);
  };

  return Object.entries(VERBS).flatMap(([column, verb]) => {
    const a = read(column, away);
    const b = read(column, home);
    if (a === null || b === null) return [];
    const [more, less] = a >= b ? [away, home] : [home, away];
    const text =
      a === b
        ? `The ${nickname(away)} and ${nickname(home)} were level on ${column.replace('_', ' ')}, ${a} each.`
        : `The ${nickname(more)} ${verb} the ${nickname(less)}, ${Math.max(a, b)} to ${Math.min(a, b)}.`;
    return [{ id: `compare:${column}`, text }];
  });
}

const firstZero = (team: string, what: string, games: number) =>
  `This was the first of the ${nickname(team)}' ${games} games this season in which they ${what}.`;

function turnoverContext(claim: Claim): Fact[] {
  const earlier = claim.comparator?.values ?? [];
  if (typeof claim.value !== 'number' || earlier.length < MIN_EARLIER_GAMES) return [];
  if (!earlier.every((value) => typeof value === 'number')) return [];
  const counts = earlier as number[];
  const standing =
    claim.value > Math.max(...counts)
      ? 'their most in a game so far this season, more'
      : claim.value < Math.min(...counts)
        ? 'their fewest in a game so far this season, fewer'
        : null;
  if (!standing) return [];
  if (claim.value === 0) {
    const text = firstZero(claim.team, 'did not turn the ball over', counts.length + 1);
    return [{ id: `context:${claim.id}`, text }];
  }
  return [
    {
      id: `context:${claim.id}`,
      text: `The ${nickname(claim.team)}' ${claim.value} turnovers were ${standing} than in any of their ${counts.length} earlier games.`,
    },
  ];
}

const MAX_NEW_STARTS = 3;

/**
 * Describes a starter only when the job recently changed hands: a first start that season, a
 * return, or up to a third straight start. An unchanged starter is not news.
 */
function starterText(claim: Claim): string | null {
  // Only this team's games are listed, so nothing can be said about starts elsewhere.
  if (claim.startedElsewhere) return null;
  const starter = String(claim.value);
  const earlier = claim.comparator?.values ?? [];
  if (earlier.length === 0 || earlier.some((name) => !name)) return null;
  const last = earlier.lastIndexOf(starter);
  const since = earlier.findLastIndex((name) => name !== starter);
  const inARow = earlier.length - since;
  if (since === -1 || inARow > MAX_NEW_STARTS) return null;

  const counts = new Map<string, number>();
  for (const name of earlier) counts.set(String(name), (counts.get(String(name)) ?? 0) + 1);
  const list = [...counts].map(([name, count]) => `${name} ${count}`).join(', ');
  const [season, week] = (claim.comparator?.gameIds[last] ?? '').split('_').map(Number);
  const news =
    last === -1
      ? `the first start that season for ${starter}`
      : inARow === 1
        ? `the first start for ${starter} since ${weekName(season, week, claim.team)}`
        : `start number ${inARow} in a row for ${starter}, after ${earlier[since]} started`;
  return `${starter} started at quarterback for the ${nickname(claim.team)}, ${news}. Earlier starts for the ${nickname(claim.team)} that season: ${list}.`;
}

const HIGH_WORDS: Record<HighStat, string> = {
  points: 'points',
  passing_yards: 'passing yards',
  rushing_yards: 'rushing yards',
  sacks_suffered: 'sacks taken',
};

const ZERO_WORDS: Partial<Record<HighStat, string>> = {
  points: 'did not score',
  sacks_suffered: 'were not sacked',
};

function seasonHighs(packet: Packet): Fact[] {
  return (packet.highs ?? []).map(({ team, stat, value, extreme, games }) => {
    const zero = value === 0 ? ZERO_WORDS[stat] : undefined;
    return {
      id: `high:${stat}:${team}`,
      text: zero
        ? firstZero(team, zero, games)
        : `The ${nickname(team)}' ${value} ${HIGH_WORDS[stat]} were their ${extreme} in a game so far this season, through ${games} games.`,
    };
  });
}

const times = (count: number) => (count === 1 ? 'once' : `${count} times`);
const CREDIT = 'which contributed to their win.';
const MIN_TAKEAWAY_EDGE = 2;
const MIN_SACK_EDGE = 3;

/**
 * The only stats a story may credit for a win: clear edges in takeaways, sacks or return
 * touchdowns. Yardage is never credited, since losing teams often pile it up.
 */
function swingFacts(packet: Packet): Fact[] {
  const { home, away, score, teamRows, claims } = packet;
  if (score[home] === score[away]) return [];
  const [winner, loser] = score[home] > score[away] ? [home, away] : [away, home];
  const stat = (team: string, ...columns: string[]) => {
    const values = columns.map((column) => teamRows[team]?.[column]);
    return values.some((value) => value === null || value === undefined || value === '')
      ? null
      : values.reduce((total, value) => total + Number(value), 0);
  };
  const turnovers = (team: string) => {
    const claim = claims.find((c) => c.id === `turnovers:${team}`);
    return claim?.status === 'ok' && typeof claim.value === 'number' ? claim.value : null;
  };
  const name = nickname(winner);
  const facts: Fact[] = [];

  const [given, taken] = [turnovers(winner), turnovers(loser)];
  if (given !== null && taken !== null && taken - given >= MIN_TAKEAWAY_EDGE) {
    facts.push({
      id: `swing:takeaways:${winner}`,
      text: `The ${name} took the ball away ${times(taken)} ${given ? `and turned it over ${times(given)}` : 'without turning it over'}, ${CREDIT}`,
    });
  }
  const [sacked, sacks] = [stat(winner, 'sacks_suffered'), stat(loser, 'sacks_suffered')];
  if (sacked !== null && sacks !== null && sacks - sacked >= MIN_SACK_EDGE) {
    facts.push({
      id: `swing:sacks:${winner}`,
      text: `The ${name} sacked the ${nickname(loser)} ${times(sacks)} and ${sacked ? `were sacked ${times(sacked)}` : 'were never sacked'}, ${CREDIT}`,
    });
  }
  const returnTds = (team: string) => stat(team, 'def_tds', 'special_teams_tds');
  const [scored, allowed] = [returnTds(winner), returnTds(loser)];
  if (scored !== null && allowed !== null && scored > allowed) {
    const plural = scored === 1 ? '' : 's';
    facts.push({
      id: `swing:return-tds:${winner}`,
      text: `The ${name} scored ${scored} defensive or special teams touchdown${plural}, ${CREDIT}`,
    });
  }
  return facts;
}

export function packetFacts(packet: Packet): Fact[] {
  const { home, away, score, week, season } = packet;
  const [winner, loser] = score[home] >= score[away] ? [home, away] : [away, home];
  const result =
    score[home] === score[away]
      ? `The ${nickname(away)} and ${nickname(home)} tied ${score[home]}-${score[away]}`
      : `The ${nickname(winner)} beat the ${nickname(loser)} ${score[winner]}-${score[loser]}, a margin of ${score[winner] - score[loser]} points,`;
  const facts: Fact[] = [
    ...(packet.rareFacts ?? []).map((fact) => ({
      id: ['rare', fact.kind, fact.team, fact.stat ?? fact.milestone?.kind]
        .filter(Boolean)
        .join(':'),
      text: factText(fact, packet),
    })),
    {
      id: 'score',
      text: `${result} in ${whenPlayed(season, week, home)}. ${
        roundOf(packet.seasonType) === 'SB'
          ? // Always listed as neutral, even in one team's own stadium.
            'The facts do not say where it was played.'
          : packet.neutral
            ? 'The game was at a neutral site.'
            : `The ${nickname(home)} were the home team and the ${nickname(away)} were the road team.`
      }`,
    },
  ];

  for (const claim of packet.claims) {
    if (claim.status !== 'ok') continue;
    const name = nickname(claim.team);
    const earlier = claim.comparator?.values ?? [];
    if (claim.id.startsWith('turnovers:')) {
      facts.push({
        id: claim.id,
        text:
          `The ${name} turned the ball over ${claim.value} times ` +
          `(${claim.operands?.passing_interceptions} interceptions, ${claim.operands?.fumbles_lost_total} lost fumbles).` +
          (earlier.length && earlier.every((value) => value !== null)
            ? ` In their ${earlier.length} earlier games that season, in order: ${earlier.join(', ')}.`
            : ''),
      });
    } else {
      const text = starterText(claim);
      if (text) facts.push({ id: claim.id, text });
    }
  }

  for (const team of [away, home]) {
    const row = packet.teamRows[team] ?? {};
    const stats = STATS.flatMap(([column, label]) =>
      !row[column] ? [] : [`${row[column]} ${label}`]
    );
    if (stats.length) {
      facts.push({ id: `offense:${team}`, text: `The ${nickname(team)} had ${stats.join(', ')}.` });
    }
  }
  const context = packet.claims
    .filter((claim) => claim.status === 'ok' && claim.id.startsWith('turnovers:'))
    .flatMap(turnoverContext);
  return [
    ...facts,
    ...swingFacts(packet),
    ...seasonHighs(packet),
    ...context,
    ...comparisons(packet),
  ];
}

const NUMBER_WORDS =
  'zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen'.split(
    ' '
  );
const ORDINALS =
  'zeroth first second third fourth fifth sixth seventh eighth ninth tenth eleventh twelfth thirteenth fourteenth fifteenth sixteenth seventeenth eighteenth nineteenth'.split(
    ' '
  );
const TENS = 'twenty thirty forty fifty sixty seventy eighty ninety'.split(' ');
const OTHER_COUNTS: Record<string, number> = { once: 1, twice: 2, dozen: 12, hundred: 100 };
const CAUSAL =
  /\b(because|due to|thanks to|led to|leading to|cost|sealed|proved|forced|drove|caused|resulted in|the difference)\b/i;

// Crediting a stat for the result is allowed only from a swing fact.
const CREDITS = /\b(contribut\w*|helped|helps|helping|help)\b/i;
// No fact can support these words.
const NEVER = /\b(debut|historic|history|ever|finally|rotation)\b/i;
// These are claims about other games, so a cited fact has to make the same one.
// "Since" counts only before a time, because it often just means "because". "First two games" and
// "most of it" are not rankings, but "most of the season" is.
const WHEN_CITED =
  /\b(streak|record|rare|rarely|first(?! (?:\d|two|three|four|five|six|half|quarter))|most(?! of (?:it|that|them)\b)|fewest|since(?= (?:\d|last|week|January|February|March|April|May|June|July|August|September|October|November|December)))\b/gi;

function unsupportedHistory(text: string, cited: string): string | undefined {
  const known = new Set((cited.match(WHEN_CITED) ?? []).map((word) => word.toLowerCase()));
  return (
    NEVER.exec(text)?.[0] ??
    (text.match(WHEN_CITED) ?? []).find((word) => !known.has(word.toLowerCase()))
  );
}

export function numbers(text: string): number[] {
  const words =
    text
      .toLowerCase()
      .replace(/\b49ers\b|\btwo teams\b|\b(?:not|never)(?: \w+)? once\b|\bonce again\b/g, '')
      .match(/\d+|[a-z]+/g) ?? [];
  const unit = (word = '') => Math.max(NUMBER_WORDS.indexOf(word), ORDINALS.indexOf(word));
  const isTens = (word = '') => TENS.includes(word);
  return words.flatMap((word, index) => {
    if (/^\d/.test(word)) return [Number(word)];
    if (word in OTHER_COUNTS) return [OTHER_COUNTS[word]];
    const value = unit(word);
    const next = unit(words[index + 1]);
    if (isTens(word)) return [(TENS.indexOf(word) + 2) * 10 + (next > 0 && next < 10 ? next : 0)];
    // Already added to the tens before it.
    if (value > 0 && value < 10 && isTens(words[index - 1])) return [];
    // "one" is usually a pronoun in prose, and "first" is checked as a claim about other games.
    return value >= 0 && word !== 'one' && word !== 'first' ? [value] : [];
  });
}

// Drops the list's closing period and any generational suffix before taking the last word.
const surname = (name: string): string =>
  name
    .replace(/(\s+(Jr|Sr|II|III|IV|V))?\.*\s*$/, '')
    .split(' ')
    .pop() ?? name;

/** Surnames of the players in the facts or in `people`, and the team nicknames in the facts. */
function names(facts: Fact[], people: string[]): string[] {
  const all = facts.map((fact) => fact.text).join(' ');
  const players = facts
    .filter((fact) => fact.id.startsWith('starting_qb:'))
    .flatMap((fact) => {
      const [starter, earlier] = fact.text.split(/Earlier starts for the .+? that season: /);
      const others = earlier?.split(', ').map((entry) => entry.replace(/ \d+\.?$/, '')) ?? [];
      return [starter.split(' started at quarterback')[0], ...others].map(surname);
    });
  const teams = LEAGUE.map((entry) => entry.team.name).filter((name) => all.includes(name));
  return [...new Set([...players, ...people.map(surname), ...teams])];
}

/** Everyone who started for either team that season, including starters left out of the facts. */
export const starters = ({ claims }: Packet): string[] => [
  ...new Set(
    claims
      .filter(({ id }) => id.startsWith('starting_qb:'))
      .flatMap(({ value, comparator }) => [value, ...(comparator?.values ?? [])])
      .filter((name) => typeof name === 'string')
  ),
];

/** `people` are players a writer might know about but may name only when a cited fact does. */
export function checkDraft(draft: Draft, facts: Fact[], people: string[] = []): string[] {
  if (draft.decision === 'skip') return [];
  const byId = new Map(facts.map((fact) => [fact.id, fact.text]));
  const known = names(facts, people);
  const problems: string[] = [];
  if (!Array.isArray(draft.sentences) || draft.sentences.some((s) => !Array.isArray(s.facts))) {
    return ['draft has the wrong shape'];
  }

  const lines = [
    { label: 'headline', text: draft.headline, facts: facts.map((fact) => fact.id) },
    ...draft.sentences.map((s, i) => ({ label: `sentence ${i + 1}`, ...s })),
  ];
  for (const line of lines) {
    const flag = (problem: string) => problems.push(`${line.label}: ${problem}`);
    const unknown = line.facts.filter((id) => !byId.has(id));
    if (line.facts.length === 0) flag('cites no fact');
    if (unknown.length) flag(`cites unknown fact ${unknown.join(', ')}`);
    if (line.facts.length === 0 || unknown.length) continue;

    const cited = line.facts.map((id) => byId.get(id)).join(' ');
    const allowed = new Set(numbers(cited));
    const invented = numbers(line.text).filter((n) => !allowed.has(n));
    if (invented.length) flag(`number not in cited facts: ${invented.join(', ')}`);
    const uncited = known.filter((name) => line.text.includes(name) && !cited.includes(name));
    if (uncited.length) flag(`name not in cited facts: ${uncited.join(', ')}`);
    const causal = CAUSAL.exec(line.text);
    if (causal) flag(`claims a cause: "${causal[0]}"`);
    const credit = CREDITS.exec(line.text);
    if (credit && !line.facts.some((id) => id.startsWith('swing:'))) {
      flag(`credits a stat without a swing fact: "${credit[0]}"`);
    }
    const history = unsupportedHistory(line.text, cited);
    if (history) flag(`claims history: "${history}"`);
  }
  return problems;
}

/** Checks a new story, which also has to be 2 or 3 sentences long. */
export function checkStory(draft: Draft, facts: Fact[], people: string[] = []): string[] {
  const problems = checkDraft(draft, facts, people);
  const count = Array.isArray(draft.sentences) ? draft.sentences.length : 0;
  if (count === 2 || count === 3) return problems;
  return [...problems, `story: has ${count} sentences, not 2 or 3`];
}
