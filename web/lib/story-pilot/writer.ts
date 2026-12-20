// Turns a packet into citable facts and checks a model draft against them. The checks are
// lexical: they catch invented numbers, names and causes, not a swapped direction or negation.

import { LEAGUE } from '@/lib/teams/league';

import { nickname } from './nickname';
import type { Claim, Packet } from './packet';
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

function turnoverContext(claim: Claim): Fact[] {
  const earlier = claim.comparator?.values ?? [];
  if (typeof claim.value !== 'number' || earlier.length === 0) return [];
  if (!earlier.every((value) => typeof value === 'number')) return [];
  const counts = earlier as number[];
  const standing =
    claim.value > Math.max(...counts)
      ? 'their most of the season so far, more than in any of'
      : claim.value < Math.min(...counts)
        ? 'their fewest of the season so far, fewer than in any of'
        : 'within the range of';
  return [
    {
      id: `context:${claim.id}`,
      text: `The ${nickname(claim.team)}' ${claim.value} turnovers were ${standing} their ${counts.length} earlier games that season.`,
    },
  ];
}

/** States how many starts each quarterback has, so a writer cannot infer a pattern from names. */
function starterText(starter: string, team: string, earlier: Claim['value'][]): string {
  const counts = new Map<string, number>();
  for (const name of earlier) {
    if (name) counts.set(String(name), (counts.get(String(name)) ?? 0) + 1);
  }
  const lead = `${starter} started at quarterback for the ${team}`;
  if (counts.size === 0) return `${lead}.`;
  const prior = counts.get(starter) ?? 0;
  const share = prior
    ? `making ${prior + 1} starts in ${earlier.length + 1} games that season`
    : `the first start that season for ${starter}`;
  const list = [...counts].map(([name, count]) => `${name} ${count}`).join(', ');
  return `${lead}, ${share}. Earlier starts that season: ${list}.`;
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
      id: `rare:${fact.kind}:${fact.team}`,
      text: factText(fact, packet),
    })),
    {
      id: 'score',
      text: `${result} in week ${week} of ${season}. The ${nickname(home)} were the home team and the ${nickname(away)} were the road team.`,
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
      facts.push({ id: claim.id, text: starterText(String(claim.value), name, earlier) });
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
  return [...facts, ...comparisons(packet), ...context];
}

const NUMBER_WORDS = 'zero one two three four five six seven eight nine ten eleven twelve'.split(
  ' '
);
const CAUSAL =
  /\b(because|due to|thanks to|led to|leading to|cost|sealed|proved|forced|drove|caused|resulted in|the difference)\b/i;

// No fact can support these words.
const NEVER = /\b(debut|historic|history|ever|finally|rotation)\b/i;
// These are claims about other games, so a cited fact has to make the same one.
// "Since" counts only before a time, because it often just means "because". "First two games" and
// "most of it" are not rankings.
const WHEN_CITED =
  /\b(streak|record|rare|rarely|first(?! (?:\d|two|three|four|five|six|half|quarter))|most(?! of )|fewest|since(?= (?:\d|last|week|January|February|March|April|May|June|July|August|September|October|November|December)))\b/gi;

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
      .replace(/\b49ers\b/g, '')
      .match(/\d+|[a-z]+/g) ?? [];
  return words.flatMap((word) => {
    if (/^\d/.test(word)) return [Number(word)];
    const index = NUMBER_WORDS.indexOf(word);
    // "one" is usually a pronoun in prose, so it is not treated as a count.
    return index >= 0 && word !== 'one' ? [index] : [];
  });
}

// Drops the list's closing period and any generational suffix before taking the last word.
const surname = (name: string): string =>
  name
    .replace(/(\s+(Jr|Sr|II|III|IV|V))?\.*\s*$/, '')
    .split(' ')
    .pop() ?? name;

/** Player surnames and team nicknames that appear anywhere in the facts. */
function names(facts: Fact[]): string[] {
  const all = facts.map((fact) => fact.text).join(' ');
  const players = facts
    .filter((fact) => fact.id.startsWith('starting_qb:'))
    .flatMap((fact) => {
      const [starter, earlier] = fact.text.split('Earlier starts that season: ');
      const others = earlier?.split(', ').map((entry) => entry.replace(/ \d+\.?$/, '')) ?? [];
      return [starter.split(' started at quarterback')[0], ...others].map(surname);
    });
  const teams = LEAGUE.map((entry) => entry.team.name).filter((name) => all.includes(name));
  return [...new Set([...players, ...teams])];
}

export function checkDraft(draft: Draft, facts: Fact[]): string[] {
  if (draft.decision === 'skip') return [];
  const byId = new Map(facts.map((fact) => [fact.id, fact.text]));
  const known = names(facts);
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
    const history = unsupportedHistory(line.text, cited);
    if (history) flag(`claims history: "${history}"`);
  }
  return problems;
}
