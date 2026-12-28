import Foundation
import Supabase
import SwiftData
import Testing
@testable import Depth

// Opt-in measurement of what real screens read from a live backend: requests and response bytes.
// Skipped unless the three MEASURE_ variables are set, so it never runs in CI:
//
//   TEST_RUNNER_MEASURE_SUPABASE_URL=… TEST_RUNNER_MEASURE_SUPABASE_KEY=… \
//   TEST_RUNNER_MEASURE_STAT_FILES_URL=… xcodebuild test \
//   -only-testing:'DepthTests/measureDataUsage()' …
//
// Only publishable keys belong here: every read is one the app already makes anonymously.

private final class MeteringProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var log: [(path: String, bytes: Int)] = []
    private static let forwarder = URLSession(configuration: .ephemeral)

    static func reset() { lock.withLock { log = [] } }
    static var entries: [(path: String, bytes: Int)] { lock.withLock { log } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.forwarder.dataTask(with: request) { data, response, error in
            if let error {
                self.client?.urlProtocol(self, didFailWithError: error)
                return
            }
            let path = self.request.url?.lastPathComponent ?? "?"
            Self.lock.withLock { Self.log.append((path, data?.count ?? 0)) }
            if let response {
                self.client?.urlProtocol(
                    self, didReceive: response, cacheStoragePolicy: .notAllowed)
            }
            if let data { self.client?.urlProtocol(self, didLoad: data) }
            self.client?.urlProtocolDidFinishLoading(self)
        }.resume()
    }

    override func stopLoading() {}
}

/// Background revalidations have no handle the caller can await, so wait for quiet.
private func settle() async throws {
    var last = -1
    while MeteringProtocol.entries.count != last {
        last = MeteringProtocol.entries.count
        try await Task.sleep(for: .seconds(3))
    }
}

private func report(_ scenario: String, started: ContinuousClock.Instant) {
    let entries = MeteringProtocol.entries
    let bytes = entries.reduce(0) { $0 + $1.bytes }
    let byPath = Dictionary(grouping: entries, by: \.path)
        .map { "\($0.key)=\($0.value.count)/\($0.value.reduce(0) { $0 + $1.bytes } / 1024)KB" }
        .sorted()
        .joined(separator: " ")
    let elapsed = ContinuousClock.now - started
    print(
        "MEASURE \(scenario): requests=\(entries.count) kb=\(bytes / 1024) "
            + "elapsed=\(elapsed) | \(byPath)")
}

private let measureEnvironment = ProcessInfo.processInfo.environment

@Test(.enabled(if: measureEnvironment["MEASURE_SUPABASE_URL"] != nil))
@MainActor
func measureDataUsage() async throws {
    let url = try #require(measureEnvironment["MEASURE_SUPABASE_URL"].flatMap(URL.init(string:)))
    let key = try #require(measureEnvironment["MEASURE_SUPABASE_KEY"])
    let files = try #require(
        measureEnvironment["MEASURE_STAT_FILES_URL"].flatMap(URL.init(string:)))
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [MeteringProtocol.self]
    let session = URLSession(configuration: configuration)
    let client = SupabaseClient(
        supabaseURL: url, supabaseKey: key,
        options: SupabaseClientOptions(global: .init(session: session)))
    let schema = Schema(DepthCacheSchema.models)
    let container = try ModelContainer(
        for: schema,
        configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
    )
    let repository = CachingDepthRepository(
        underlying: SupabaseDepthRepository(
            client: client,
            statFiles: StatFilesClient(
                baseURL: files, load: { try await session.data(for: $0) })),
        store: CachedSnapshotStore(modelContainer: container))

    func measure(_ scenario: String, _ body: () async throws -> Void) async throws {
        MeteringProtocol.reset()
        let started = ContinuousClock.now
        try await body()
        let finished = ContinuousClock.now
        try await settle()
        report(scenario, started: started + (ContinuousClock.now - finished))
    }

    try await measure("team-snapshot") {
        _ = try await repository.teamSnapshot(teamId: "seahawks")
    }
    try await measure("stats-first-open") {
        await TeamStatsViewModel(teamId: "seahawks", repository: repository).load()
    }
    try await measure("stats-revisit") {
        await TeamStatsViewModel(teamId: "seahawks", repository: repository).load()
    }
    try await measure("stats-second-team") {
        await TeamStatsViewModel(teamId: "bills", repository: repository).load()
    }
    try await measure("playoff-picture") {
        _ = try await repository.playoffPicture(
            season: SupabaseDepthRepository.injuryReportSeason())
    }
}
