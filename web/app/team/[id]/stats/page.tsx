import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { dbRosterSource, getNextGame, getRosterLeaders } from '@/lib/roster-source.db';
import TeamStatsView from '@/components/TeamStatsView';

type Params = { params: Promise<{ id: string }> };

// Cache Components: staleness/revalidation lives on the `'use cache'` functions in
// lib/roster-source.db.ts (cacheLife('ingest')) — see that file and next.config.ts.

// No generateStaticParams: renders on first request, then caches — same
// shape as app/team/[id]/page.tsx.
export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { id } = await params;
  const page = await dbRosterSource.getTeamStats(id);
  if (!page) {
    return { title: 'Team not found · The Sticks' };
  }
  const fullName = `${page.team.city} ${page.team.name}`;
  return {
    title: `${fullName} Stats · The Sticks`,
    description: `Season record and coaching staff for the ${fullName}.`,
    alternates: { canonical: `/team/${id}/stats` },
  };
}

export default async function TeamStatsPage({ params }: Params) {
  const { id } = await params;
  // Team metadata for all 32 (for the header's switcher) is lightweight — no player
  // data — same rationale as app/team/[id]/page.tsx's `teams` fetch.
  const [page, teams, nextGame] = await Promise.all([
    dbRosterSource.getTeamStats(id),
    dbRosterSource.listTeams(),
    getNextGame(id),
  ]);
  if (!page) {
    notFound();
  }

  // Every season tab shows its own leaders, read together in one batch.
  const leadersBySeason = await getRosterLeaders(
    id,
    page.seasons.map((s) => s.season)
  );

  return (
    <TeamStatsView
      team={page.team}
      teams={teams}
      seasons={page.seasons}
      leagueRanksBySeason={page.leagueRanksBySeason}
      incomingCoach={page.incomingCoach}
      upcomingSeason={page.upcomingSeason}
      currentSeason={page.currentSeason}
      leadersBySeason={leadersBySeason}
      nextGame={nextGame}
    />
  );
}
