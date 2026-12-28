import Foundation
import Supabase
import Testing
@testable import Depth

// Request budgets: what a screen reads must not grow with how much history a team has. These run
// the real repository against a stubbed server and count what it asks for.

private final class BudgetProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var requests: [String: [URL]] = [:]

    static func requests(to host: String) -> [URL] { lock.withLock { requests[host] ?? [] } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, let host = url.host(),
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return }
        Self.lock.withLock { Self.requests[host, default: []].append(url) }
        // The host names how many seasons of history the server holds.
        let seasonCount = Int(host.split(separator: "-").dropFirst().first ?? "") ?? 1
        let seasons = (0..<seasonCount).map { 2025 - $0 }
        let query = components.queryItems ?? []
        let team = #""id":"bills","abbrev":"BUF","city":"Buffalo","name":"Bills""#
        let teamRow = "{\(team),\"conference\":\"AFC\",\"division\":\"East\",\"uniforms\":[]}"
        let body: String
        var status = 200
        switch url.lastPathComponent {
        case "teams":
            body = query.contains { $0.name == "id" } ? teamRow : "[\(teamRow)]"
        case "team_stats":
            body = rows(seasons) {
                #"{"team_id":"bills","season":\#($0),"overall_wins":9,"overall_losses":8}"#
            }
        case "schedules":
            body = rows(seasons + [2025 - seasonCount]) { #"{"team_id":"bills","season":\#($0)}"# }
        case "players":
            body = #"[{"id":"1","team_id":"bills","name":"A B","number":1,"position":"QB"}]"#
        case "seasons.json":
            status = 404
            body = "{}"
        default:
            body = "[]"
        }
        guard
            let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: nil,
                headerFields: ["Content-Type": "application/json"])
        else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    private func rows(_ seasons: [Int], _ row: (Int) -> String) -> String {
        "[" + seasons.map(row).joined(separator: ",") + "]"
    }
}

private func budgetRepository(host: String) throws -> SupabaseDepthRepository {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [BudgetProtocol.self]
    let session = URLSession(configuration: configuration)
    let base = try #require(URL(string: "https://\(host)"))
    return SupabaseDepthRepository(
        client: SupabaseClient(
            supabaseURL: base, supabaseKey: "test",
            options: SupabaseClientOptions(global: .init(session: session))),
        statFiles: StatFilesClient(baseURL: base, load: { try await session.data(for: $0) }))
}

private func count(_ table: String, host: String) -> Int {
    BudgetProtocol.requests(to: host).filter { $0.lastPathComponent == table }.count
}

@Test @MainActor func statsOpenCostDoesNotGrowWithSeasons() async throws {
    var totals: [Int] = []
    for seasons in [3, 27] {
        let host = "budget-\(seasons)-open"
        await TeamStatsViewModel(teamId: "bills", repository: try budgetRepository(host: host))
            .load()
        totals.append(BudgetProtocol.requests(to: host).count)
    }
    #expect(totals[0] == totals[1])
    #expect(totals[1] <= 24)
}

@Test @MainActor func leagueWideReadsAreSharedBetweenTeams() async throws {
    let host = "budget-5-shared"
    let repository = try budgetRepository(host: host)
    _ = try await repository.teamStats(teamId: "bills")
    let lineReads = count("team_line_stats", host: host)
    _ = try await repository.teamStats(teamId: "bills")
    // Only the team's own line read is repeated, not the league-wide one.
    #expect(count("team_line_stats", host: host) == lineReads + 1)

    _ = try await repository.teamSchedule(teamId: "bills", season: 2025)
    let teamReads = count("teams", host: host)
    _ = try await repository.teamSchedule(teamId: "bills", season: 2024)
    #expect(count("teams", host: host) == teamReads)
}

@Test(arguments: [(2027, 1, 2026), (2027, 2, 2026), (2027, 3, 2027), (2027, 9, 2027)])
func injuryReportsStayOnASeasonUntilItsLastGameIsPlayed(year: Int, month: Int, season: Int) throws {
    let date = try #require(
        Calendar(identifier: .gregorian).date(
            from: DateComponents(year: year, month: month, day: 15)))
    #expect(SupabaseDepthRepository.injuryReportSeason(at: date) == season)
}

@Test func snapshotReadsOnlyRecentFormations() async throws {
    let host = "budget-1-snapshot"
    _ = try? await budgetRepository(host: host).teamSnapshot(teamId: "bills")
    let query = try #require(BudgetProtocol.requests(to: host).first?.query())
    // A season's charting can publish after the February rollover, so the floor reaches back far
    // enough that the last published season still comes through.
    #expect(query.contains("team_formations.season=gte.\(currentRosterSeason() - 2)"))
}

@Test func playoffPictureCostDoesNotGrowWithSeasons() async throws {
    for seasons in [3, 27] {
        let host = "budget-\(seasons)-playoffs"
        let repository = try budgetRepository(host: host)
        _ = try await repository.playoffPicture(season: 2025)
        // The season's playoff games, its standings and the shared team list.
        #expect(BudgetProtocol.requests(to: host).count == 3)
        _ = try await repository.playoffPicture(season: 2025)
        #expect(BudgetProtocol.requests(to: host).count == 5)
    }
}
