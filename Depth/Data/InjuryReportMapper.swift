import Foundation

// Selects the latest reported week and decides whether it can still be called current.
// Freshness lives here rather than in a view: the report is current while it covers the
// team's last played game or a later week, the source was published within the window,
// and (for the played week) that game is no older than the window.
enum InjuryReportMapper {
    static let currentWindow: TimeInterval = 8 * 24 * 60 * 60

    static func map(
        teamId: String,
        season: Int,
        rows: [InjuryReportDTO],
        games: [InjuryScheduleGameDTO],
        now: Date
    ) throws -> InjuryReport {
        guard let week = rows.map(\.week).max() else { return .unavailable(teamId: teamId) }
        let latest = rows.filter { $0.week == week }

        let published = try latest.map { row in
            guard let date = Timestamp.parseISO8601(row.sourceUpdatedAt) else {
                throw DepthError.decoding("invalid injury report timestamp")
            }
            return (value: row.sourceUpdatedAt, date: date)
        }
        guard let source = published.max(by: { $0.date < $1.date }) else {
            return .unavailable(teamId: teamId)
        }

        return InjuryReport(
            teamId: teamId,
            freshness: isCurrent(week: week, published: source.date, games: games, now: now)
                ? .current : .stale,
            season: season,
            week: week,
            sourceUpdatedAt: source.value,
            players: latest.map(mapPlayer).sorted { $0.playerId < $1.playerId }
        )
    }

    private static func isCurrent(
        week: Int,
        published: Date,
        games: [InjuryScheduleGameDTO],
        now: Date
    ) -> Bool {
        guard now.timeIntervalSince(published) <= currentWindow else { return false }
        let played = games.filter { $0.gameType != "PRE" && $0.homeScore != nil }
        guard let last = played.max(by: { $0.week < $1.week }) else { return true }
        if week != last.week { return week > last.week }
        guard let day = last.gameday.flatMap(parseDay) else { return true }
        return now.timeIntervalSince(day) <= currentWindow
    }

    private static func parseDay(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter.date(from: value)
    }

    private static func mapPlayer(_ row: InjuryReportDTO) -> PlayerInjuryReport {
        PlayerInjuryReport(
            playerId: row.playerId,
            reportStatus: row.reportStatus.flatMap(InjuryReportStatus.init(rawValue:)),
            practiceStatus: row.practiceStatus.flatMap(InjuryPracticeStatus.init(rawValue:)),
            primaryInjury: row.primaryInjury,
            secondaryInjury: row.secondaryInjury
        )
    }
}
