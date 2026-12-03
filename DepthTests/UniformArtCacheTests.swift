import Foundation
import Testing

@testable import Depth

private actor FetchLog {
    private(set) var urls: [URL] = []
    func record(_ url: URL) { urls.append(url) }
}

@Suite struct UniformArtCacheTests {
    private static func store(_ url: URL, in cache: URLCache) {
        let response = HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: nil,
            headerFields: ["Cache-Control": "public, max-age=3600"])!
        cache.storeCachedResponse(
            CachedURLResponse(response: response, data: Data([1])),
            for: URLRequest(url: url))
    }

    private static func urls(_ count: Int) -> [URL?] {
        (0..<count).map { URL(string: "https://example.test/\($0).webp") }
    }

    @Test func upcomingIsTheTenItemsAfterTheCurrentOne() {
        let all = Self.urls(40)
        let upcoming = UniformArt.upcoming(after: 3, in: all)
        #expect(upcoming == all[4...13].compactMap { $0 })
        #expect(upcoming.count == UniformArt.prefetchLookahead)
    }

    @Test func upcomingStopsAtTheEndOfTheList() {
        let all = Self.urls(12)
        #expect(UniformArt.upcoming(after: 9, in: all) == all[10...11].compactMap { $0 })
        #expect(UniformArt.upcoming(after: 11, in: all).isEmpty)
        #expect(UniformArt.upcoming(after: 50, in: all).isEmpty)
    }

    @Test func upcomingSkipsMissingURLsWithoutShiftingTheWindow() {
        var all = Self.urls(20)
        all[2] = nil
        let upcoming = UniformArt.upcoming(after: 0, in: all, lookahead: 3)
        #expect(upcoming == [all[1], all[3]].compactMap { $0 })
    }

    @Test func prefetchFillsTheCacheAndSkipsWhatIsAlreadyThere() async throws {
        let cache = URLCache(memoryCapacity: 1_000_000, diskCapacity: 0)
        let cached = try #require(URL(string: "https://example.test/cached.webp"))
        let fresh = try #require(URL(string: "https://example.test/fresh.webp"))
        Self.store(cached, in: cache)
        let fetched = FetchLog()

        await UniformArt.prefetch([cached, fresh]) { url in
            await fetched.record(url)
        } isCached: { url in
            cache.cachedResponse(for: URLRequest(url: url)) != nil
        }

        #expect(await fetched.urls == [fresh])
    }

    @Test func prefetchStopsWhenCancelled() async throws {
        let all = Self.urls(5).compactMap { $0 }
        let fetched = FetchLog()
        let task = Task {
            await UniformArt.prefetch(all) { url in
                await fetched.record(url)
                withUnsafeCurrentTask { $0?.cancel() }
            } isCached: { _ in
                false
            }
        }
        await task.value
        #expect(await fetched.urls.count == 1)
    }

    @Test func removeCachedArtDropsBothRastersForTheGivenKitsOnly() throws {
        let cache = URLCache(memoryCapacity: 1_000_000, diskCapacity: 0)
        let jersey = try #require(UniformArt.jerseyURL(for: "bills-home-2025"))
        let full = try #require(UniformArt.fullURL(for: "bills-home-2025"))
        let other = try #require(UniformArt.jerseyURL(for: "jets-home-2025"))
        for url in [jersey, full, other] { Self.store(url, in: cache) }

        UniformArt.removeCachedArt(for: ["bills-home-2025"], from: cache)

        #expect(cache.cachedResponse(for: URLRequest(url: jersey)) == nil)
        #expect(cache.cachedResponse(for: URLRequest(url: full)) == nil)
        #expect(cache.cachedResponse(for: URLRequest(url: other)) != nil)
    }
    @Test func diskBackedResponsesCannotOverrideAnExplicitRefresh() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        let cache = URLCache(
            memoryCapacity: 0, diskCapacity: 20 * 1024 * 1024, directory: directory)
        let jersey = try #require(UniformArt.jerseyURL(for: "bills-home-2025"))
        let full = try #require(UniformArt.fullURL(for: "bills-home-2025"))
        let other = try #require(UniformArt.jerseyURL(for: "jets-home-2025"))
        for url in [jersey, full, other] {
            let response = try #require(
                HTTPURLResponse(
                    url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                    headerFields: ["Cache-Control": "public, max-age=3600"]))
            cache.storeCachedResponse(
                CachedURLResponse(response: response, data: Data(repeating: 1, count: 64 * 1024)),
                for: URLRequest(url: url))
        }
        for _ in 0..<50 where cache.currentDiskUsage == 0 {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(
            cache.currentDiskUsage > 0, "The test must exercise disk storage, not the memory cache")
        #expect(cache.cachedResponse(for: URLRequest(url: jersey)) != nil)
        let loader = UniformArtworkLoader()
        await loader.invalidate([jersey, full])
        let changed = Data(repeating: 2, count: 64 * 1024)
        let result = try await loader.load(jersey) { request in
            #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
            return changed
        }
        #expect(result == changed)
        _ = try await loader.load(jersey) { request in
            #expect(request.cachePolicy == .useProtocolCachePolicy)
            return changed
        }
        _ = try await loader.load(full) { request in
            #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
            return changed
        }
        #expect(cache.cachedResponse(for: URLRequest(url: other)) != nil)
        cache.removeAllCachedResponses()

    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["DEPTH_LIVE_ART_CACHE_CHECK"] == "1"))
    func explicitRefreshReplacesDiskCachedBytesFromThePublishedOrigin() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        let cache = URLCache(
            memoryCapacity: 0, diskCapacity: 20 * 1024 * 1024, directory: directory)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = cache
        configuration.requestCachePolicy = .useProtocolCachePolicy
        configuration.timeoutIntervalForRequest = 30
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel(); cache.removeAllCachedResponses() }
        let url = try #require(UniformArt.jerseyURL(for: "bills-home-2011"))
        let response = try #require(
            HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Cache-Control": "public, max-age=3600"]))
        let old = Data(repeating: 1, count: 64 * 1024)
        cache.storeCachedResponse(
            CachedURLResponse(response: response, data: old), for: URLRequest(url: url))
        for _ in 0..<50 where cache.currentDiskUsage == 0 {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(cache.currentDiskUsage > 0)
        let (cached, _) = try await session.data(
            for: URLRequest(url: url, cachePolicy: .returnCacheDataDontLoad))
        #expect(cached == old)
        let loader = UniformArtworkLoader()
        await loader.invalidate([url])
        let fresh = try await loader.load(url) { request in
            let (data, response) = try await session.data(for: request)
            #expect((response as? HTTPURLResponse)?.statusCode == 200)
            return data
        }
        #expect(fresh != old)
        #expect(fresh.count > 1000)
        print(
            "Disk artwork refresh: \(cache.currentDiskUsage) disk bytes; replaced \(old.count) seeded bytes with \(fresh.count) published bytes"
        )
    }

    @Test func failedArtworkRefreshRetainsItsBypass() async throws {
        let url = try #require(UniformArt.jerseyURL(for: "bills-home-2025"))
        let loader = UniformArtworkLoader()
        await loader.invalidate([url])
        await #expect(throws: URLError.self) {
            _ = try await loader.load(url) { request in
                #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
                throw URLError(.notConnectedToInternet)
            }
        }
        _ = try await loader.load(url) { request in
            #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
            return Data([2])
        }
    }

    @Test func refreshDuringAnOlderLoadRetriesInsteadOfPublishingStaleBytes() async throws {
        let url = try #require(UniformArt.jerseyURL(for: "bills-home-2025"))
        let loader = UniformArtworkLoader()
        let probe = ArtworkFetchProbe()
        let task = Task { try await loader.load(url) { request in try await probe.fetch(request) } }
        while await probe.count < 1 { await Task.yield() }
        await loader.invalidate([url])
        await probe.finish(Data([1]))
        while await probe.count < 2 { await Task.yield() }
        await probe.finish(Data([2]))
        #expect(try await task.value == Data([2]))
        #expect(await probe.policies == [.useProtocolCachePolicy, .reloadIgnoringLocalCacheData])
    }
}

private actor ArtworkFetchProbe {
    private(set) var policies: [URLRequest.CachePolicy] = []
    private var continuation: CheckedContinuation<Data, Error>?
    var count: Int { policies.count }
    func fetch(_ request: URLRequest) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            policies.append(request.cachePolicy)
            self.continuation = continuation
        }
    }
    func finish(_ data: Data) {
        continuation?.resume(returning: data)
        continuation = nil
    }
}
