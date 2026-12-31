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
        default:
            if url.path.contains("/stats/") && url.lastPathComponent.hasSuffix(".json") {
                let season = Int(url.deletingPathExtension().lastPathComponent) ?? 2025
                body =
                    #"{"schema_version":1,"season":\#(season),"team_id":"bills","derived":{"games":17},"league_ranks":{"win_percent":1}}"#
            } else {
                body = "[]"
            }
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

private func budgetRepository(
    host: String, keepsYearOfFeed: Bool = false
) throws -> SupabaseDepthRepository {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [BudgetProtocol.self]
    let session = URLSession(configuration: configuration)
    let base = try #require(URL(string: "https://\(host)"))
    return SupabaseDepthRepository(
        client: SupabaseClient(
            supabaseURL: base, supabaseKey: "test",
            options: SupabaseClientOptions(global: .init(session: session))),
        statFiles: StatFilesClient(baseURL: base, load: { try await session.data(for: $0) }),
        yearOfFeedEnabled: { keepsYearOfFeed })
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

@Test @MainActor func statsOpenHasNoLeagueWideReadsAndReadsTwoSeasonFiles() async throws {
    let host = "budget-5-slim"
    await TeamStatsViewModel(teamId: "bills", repository: try budgetRepository(host: host)).load()
    let requests = BudgetProtocol.requests(to: host)

    // Every team-table read on the Stats path names the team; the precomputed ranks come
    // from the slim per-season files, never from an unscoped all-teams query.
    for table in ["team_stats", "team_season_stats", "team_line_stats"] {
        let reads = requests.filter { $0.lastPathComponent == table }
        #expect(!reads.isEmpty)
        for read in reads {
            let items = URLComponents(url: read, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(items.contains { $0.name == "team_id" })
        }
    }

    let files = requests.filter { $0.path.contains("/stats/") && $0.path.hasSuffix(".json") }
    #expect(files.count == 2)
    #expect(files.count <= 2)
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

@Test func gameStoriesAreOneBoundedRead() async throws {
    let host = "budget-1-stories"
    _ = try await budgetRepository(host: host).postgameStories()
    let requests = BudgetProtocol.requests(to: host)
    #expect(requests.count == 1)
    let query = try #require(requests.first?.query(percentEncoded: false))
    #expect(query.contains("published_at=gte."))
    #expect(query.contains("limit=40"))
}

@Test(arguments: [[], ["bills"], ["bills", "jets"]])
func followedTeamsAndHighlightsAreOneBoundedRead(teamIds: [String]) async throws {
    let host = "budget-1-feed\(teamIds.count)"
    _ = try await budgetRepository(host: host, keepsYearOfFeed: true)
        .feedEvents(teamIds: teamIds, kinds: .all, highlights: true, offset: 0, limit: 50)
    let requests = BudgetProtocol.requests(to: host)
    #expect(requests.count == 1)
    let url = try #require(requests.first)
    let query = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
    func values(_ name: String) -> [String] { query.filter { $0.name == name }.compactMap(\.value) }
    /// Days before now that a `gte.` filter reaches back.
    func days(_ filter: String?) throws -> Double {
        let text = try #require(filter?.split(separator: "gte.").last?.prefix { $0 != ")" })
        let date = try Date(String(text), strategy: .iso8601)
        return (Date.now.timeIntervalSince(date) / 86_400).rounded()
    }

    #expect(values("limit") == ["50"])
    #expect(try days(values("created_at").first) == 365)
    if teamIds.isEmpty {
        #expect(values("league_highlight") == ["eq.true"])
        #expect(try days(values("created_at").last) == 14)
    } else {
        let followed = try #require(values("or").first { $0.contains("team_id") })
        let list = teamIds.joined(separator: ",")
        #expect(followed.hasPrefix("(team_id.in.(\(list)),and(league_highlight.is.true,"))
        #expect(try days(followed) == 14)
    }
}

@Test func followingNobodyWithoutHighlightsReadsNothing() async throws {
    let host = "budget-1-nofeed"
    let events = try await budgetRepository(host: host, keepsYearOfFeed: true)
        .feedEvents(teamIds: [], kinds: .all, highlights: false, offset: 0, limit: 50)
    #expect(events.isEmpty)
    #expect(BudgetProtocol.requests(to: host).isEmpty)
}
