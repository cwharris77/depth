import { LEAGUE } from '@/lib/teams/league';

// The nflverse abbreviation that differs from the league seed's.
const SEED_ABBREV: Record<string, string> = { LA: 'LAR' };

export function nickname(abbrev: string): string {
  const team = LEAGUE.find((entry) => entry.team.abbrev === (SEED_ABBREV[abbrev] ?? abbrev));
  if (!team) throw new Error(`unknown team ${abbrev}`);
  return team.team.name;
}
