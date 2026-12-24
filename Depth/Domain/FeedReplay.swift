import Foundation

/// The lineup changes the feed plays on the field, one team at a time.
struct FeedReplay: Equatable, Sendable {
    struct Team: Equatable, Identifiable, Sendable {
        let id: String
        /// In the order they were recorded. Never empty.
        let changes: [TeamEvent]
        /// The reader hasn't seen these. Otherwise they are the team's latest, kept to replay.
        let isNew: Bool
    }

    struct Step: Hashable, Sendable {
        var teamId: String
        var index: Int
    }

    /// The reader's team, then teams with something new, then the rest, most recent first.
    let teams: [Team]

    static func make(
        changes: [TeamEvent], since visit: FeedVisits.Visit?, favoriteId: String?, now: Date
    ) -> FeedReplay {
        let seenThrough =
            visit?.seenThrough ?? now.addingTimeInterval(-FeedDigest.firstVisitWindow)
        let newestFirst = changes.filter(\.isLineupChange).sorted {
            $0.recordTime > $1.recordTime
        }
        var spots: Set<String> = []
        // A later change at a spot replaces the ones before it.
        let latest = newestFirst.filter {
            spots.insert("\($0.teamId)-\($0.lineupSlot)").inserted
        }
        let teams = Dictionary(grouping: latest, by: \.teamId).map { id, changes in
            let new = changes.filter { $0.recordTime > seenThrough }
            let shown =
                new.isEmpty
                ? changes.filter {
                    Calendar.current.isDate($0.recordTime, inSameDayAs: changes[0].recordTime)
                } : new
            return Team(id: id, changes: shown.reversed(), isNew: !new.isEmpty)
        }
        func rank(_ team: Team) -> Int { team.id == favoriteId ? 0 : team.isNew ? 1 : 2 }
        func latestTime(_ team: Team) -> Date { team.changes.last?.recordTime ?? .distantPast }
        return FeedReplay(
            teams: teams.sorted {
                if rank($0) != rank($1) { return rank($0) < rank($1) }
                if latestTime($0) != latestTime($1) { return latestTime($0) > latestTime($1) }
                return $0.id < $1.id
            })
    }

    func team(_ id: String) -> Team? { teams.first { $0.id == id } }

    /// The team's next change, or the next team's first. Nil after the last.
    func step(after step: Step) -> Step? {
        guard let at = teams.firstIndex(where: { $0.id == step.teamId }) else { return nil }
        if step.index + 1 < teams[at].changes.count {
            return Step(teamId: step.teamId, index: step.index + 1)
        }
        return at + 1 < teams.count ? Step(teamId: teams[at + 1].id, index: 0) : nil
    }
}
