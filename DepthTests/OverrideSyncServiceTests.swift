import Foundation
import Testing
@testable import Depth

// In-memory stand-in for the sync functions: newest edit wins, a reset is a row with no ids.
private actor FakeSyncServer: OverrideSyncRemote {
    private(set) var rows: [UUID: [OverrideKey: ServerOverride]] = [:]
    private var online = true
    private var clock: Int64 = .max
    private var onApply: (@Sendable () async -> Void)?

    func setOnline(_ value: Bool) { online = value }
    func setClock(_ value: Int64) { clock = value }
    func onNextApply(_ body: @escaping @Sendable () async -> Void) { onApply = body }
    func ids(_ user: UUID, _ position: String) -> [String]? {
        rows[user]?[OverrideKey(teamId: "giants", position: position)]?.ids
    }
    func delete(_ user: UUID, _ position: String) {
        rows[user]?[OverrideKey(teamId: "giants", position: position)] = nil
    }
    func put(_ user: UUID, _ position: String, _ ids: [String], at editedAt: Int64) {
        let key = OverrideKey(teamId: "giants", position: position)
        rows[user, default: [:]][key] = ServerOverride(key: key, ids: ids, editedAt: editedAt)
    }

    func list(userId: UUID) async throws -> [ServerOverride] {
        guard online else { throw DepthError.offline }
        return Array((rows[userId] ?? [:]).values)
    }

    func apply(userId: UUID, key: OverrideKey, ids: [String], editedAt: Int64) async throws
        -> ServerOverride
    {
        if let body = onApply {
            onApply = nil
            await body()
        }
        guard online else { throw DepthError.offline }
        let stamp = min(editedAt, clock)
        if let current = rows[userId]?[key], current.editedAt >= stamp { return current }
        let saved = ServerOverride(key: key, ids: ids, editedAt: stamp)
        rows[userId, default: [:]][key] = saved
        return saved
    }
}

@MainActor
private final class Device {
    let preferences: UserPreferences
    let service: OverrideSyncService
    private let defaults: UserDefaults
    private let server: FakeSyncServer
    private let time: Time

    final class Time { var ms: Int64 = 1_000 }

    init(_ server: FakeSyncServer, time: Time) {
        let defaults = UserDefaults(suiteName: "OverrideSync.\(UUID().uuidString)")!
        self.defaults = defaults
        self.server = server
        self.time = time
        preferences = UserPreferences(defaults: defaults)
        service = Device.makeService(preferences, defaults, server, time)
    }

    static func makeService(
        _ preferences: UserPreferences, _ defaults: UserDefaults, _ server: FakeSyncServer,
        _ time: Time
    ) -> OverrideSyncService {
        OverrideSyncService(
            preferences: preferences, defaults: defaults, remote: server,
            now: { Date(timeIntervalSince1970: Double(time.ms) / 1000) })
    }

    func relaunched() -> OverrideSyncService {
        Device.makeService(preferences, defaults, server, time)
    }

    func edit(_ position: Position, _ ids: [String], as user: UUID?) {
        time.ms += 1_000
        service.record(teamId: "giants", position: position, ids: ids, userId: user)
    }

    var order: [Position: [String]] { preferences.teamOverride(for: "giants") }
}

@MainActor
struct OverrideSyncServiceTests {
    private let server = FakeSyncServer()
    private let time = Device.Time()
    private let alice = UUID()
    private let bob = UUID()

    private func device() -> Device { Device(server, time: time) }

    @Test func keepsAnOfflineReorder() async {
        let phone = device()
        phone.edit(.qb, ["a", "b"], as: alice)
        await phone.service.sync(userId: alice)
        await server.setOnline(false)
        phone.edit(.qb, ["b", "a"], as: alice)
        await phone.service.sync(userId: alice)
        await server.setOnline(true)
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["b", "a"]])
        #expect(await server.ids(alice, "QB") == ["b", "a"])
    }

    @Test func keepsAnOfflineEditToAPositionTheServerHasNeverSeen() async {
        let phone = device()
        phone.edit(.qb, ["a", "b"], as: alice)
        await phone.service.sync(userId: alice)
        await server.setOnline(false)
        phone.edit(.rb, ["d", "c"], as: alice)
        await server.setOnline(true)
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["a", "b"], .rb: ["d", "c"]])
    }

    @Test func keepsAnOfflineReset() async {
        let phone = device()
        phone.edit(.qb, ["b", "a"], as: alice)
        await phone.service.sync(userId: alice)
        await server.setOnline(false)
        phone.edit(.qb, [], as: alice)
        await server.setOnline(true)
        await phone.service.sync(userId: alice)
        #expect(phone.order == [:])
        #expect(await server.ids(alice, "QB") == [])
    }

    @Test func aSecondDeviceDoesNotBringBackAResetOrder() async {
        let phone = device()
        let tablet = device()
        phone.edit(.qb, ["b", "a"], as: alice)
        await phone.service.sync(userId: alice)
        await tablet.service.sync(userId: alice)
        phone.edit(.qb, [], as: alice)
        await phone.service.sync(userId: alice)
        await tablet.service.sync(userId: alice)
        #expect(tablet.order == [:])
        #expect(await server.ids(alice, "QB") == [])
    }

    @Test func theLaterOfTwoOfflineEditsWins() async {
        let phone = device()
        let tablet = device()
        phone.edit(.qb, ["older"], as: alice)
        tablet.edit(.qb, ["newer"], as: alice)
        await tablet.service.sync(userId: alice)
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["newer"]])
        #expect(await server.ids(alice, "QB") == ["newer"])
    }

    @Test func anUnsentEditSurvivesARelaunch() async {
        let phone = device()
        await server.setOnline(false)
        phone.edit(.qb, ["a"], as: alice)
        await server.setOnline(true)
        await phone.relaunched().sync(userId: alice)
        #expect(await server.ids(alice, "QB") == ["a"])
    }

    @Test func anEditMadeWhileAnotherIsInFlightIsStillSent() async {
        let phone = device()
        phone.edit(.qb, ["first"], as: alice)
        let alice = alice
        await server.onNextApply { await phone.edit(.qb, ["second"], as: alice) }
        await phone.service.sync(userId: alice)
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["second"]])
        #expect(await server.ids(alice, "QB") == ["second"])
    }

    @Test func aDeviceAheadOfTheServerAdoptsTheClampedTime() async {
        let phone = device()
        await server.setClock(1_500)
        phone.edit(.qb, ["fast-clock"], as: alice)
        await phone.service.sync(userId: alice)
        await server.put(alice, "QB", ["later"], at: 1_600)
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["later"]])
    }

    @Test func anExistingUntimedOrderYieldsToTheServer() async {
        let phone = device()
        phone.preferences.setPositionOrder(teamId: "giants", position: .qb, ids: ["local"])
        phone.preferences.setPositionOrder(teamId: "giants", position: .rb, ids: ["only-here"])
        await server.put(alice, "QB", ["server"], at: 1)
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["server"], .rb: ["only-here"]])
        #expect(await server.ids(alice, "RB") == ["only-here"])
    }

    @Test func anOrderChangedOutsideTheServiceIsNotTreatedAsSynced() async {
        let phone = device()
        phone.edit(.qb, ["a"], as: alice)
        await phone.service.sync(userId: alice)
        phone.preferences.setPositionOrder(teamId: "giants", position: .qb, ids: ["elsewhere"])
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["a"]])
    }

    @Test func aRowDeletedOnTheServerResetsASyncedOrder() async {
        let phone = device()
        phone.edit(.qb, ["a"], as: alice)
        await phone.service.sync(userId: alice)
        await server.delete(alice, "QB")
        await phone.service.sync(userId: alice)
        #expect(phone.order == [:])
    }

    @Test func aFailedLoadResetsNothing() async {
        let phone = device()
        phone.edit(.qb, ["a"], as: alice)
        await phone.service.sync(userId: alice)
        await server.setOnline(false)
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["a"]])
    }

    @Test func anotherAccountNeverReceivesTheFirstAccountsOrders() async {
        let phone = device()
        await server.setOnline(false)
        phone.edit(.qb, ["alices"], as: alice)
        phone.service.signedOut()
        #expect(phone.order == [.qb: ["alices"]])
        await server.setOnline(true)
        await phone.service.sync(userId: bob)
        #expect(phone.order == [:])
        #expect(await server.ids(bob, "QB") == nil)
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["alices"]])
        #expect(await server.ids(alice, "QB") == ["alices"])
    }

    @Test func aSignedOutEditJoinsTheNextAccount() async {
        let phone = device()
        phone.edit(.qb, ["anonymous"], as: nil)
        await phone.service.sync(userId: bob)
        #expect(await server.ids(bob, "QB") == ["anonymous"])
    }

    @Test func aSignedOutEditOverAnUnsentOneKeepsBoth() async {
        let phone = device()
        await server.setOnline(false)
        phone.edit(.qb, ["alices"], as: alice)
        phone.service.signedOut()
        phone.edit(.qb, ["anonymous"], as: nil)
        await server.setOnline(true)
        await phone.service.sync(userId: bob)
        #expect(await server.ids(bob, "QB") == ["anonymous"])
        await phone.service.sync(userId: alice)
        #expect(await server.ids(alice, "QB") == ["alices"])
    }

    @Test func signingOutDuringASyncStopsIt() async {
        let phone = device()
        phone.edit(.qb, ["a"], as: alice)
        phone.edit(.rb, ["b"], as: alice)
        await server.put(alice, "TE", ["remote"], at: 1)
        await server.onNextApply { await phone.service.signedOut() }
        await phone.service.sync(userId: alice)
        #expect(phone.order == [.qb: ["a"], .rb: ["b"]])
        #expect(await server.ids(alice, "RB") == nil)
    }
}
