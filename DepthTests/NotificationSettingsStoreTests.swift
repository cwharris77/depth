import Foundation
import Testing

@testable import Depth

private actor RecordingSubscriptionService: PushSubscriptionServicing {
    private(set) var registrations: [PushRegistration] = []
    private var failing = false

    func setFailing(_ value: Bool) { failing = value }

    func register(_ registration: PushRegistration) async throws {
        if failing { throw DepthError.offline }
        registrations.append(registration)
    }
}

/// A server double whose `register` can be held open, so a test decides when and in what
/// order overlapping requests are applied.
private actor GatedSubscriptionService: PushSubscriptionServicing {
    /// Registrations in the order the server applied them.
    private(set) var applied: [PushRegistration] = []
    private(set) var maxInFlight = 0
    private var inFlight = 0
    private var holding = false
    private var appliesThenFails = false
    private var held: [CheckedContinuation<Void, Never>] = []
    private var arrivalWaiters: [CheckedContinuation<Void, Never>] = []

    func hold() { holding = true }

    /// The request reaches the server and is applied, but the caller sees an error.
    func setAppliesThenFails(_ value: Bool) { appliesThenFails = value }

    func register(_ registration: PushRegistration) async throws {
        inFlight += 1
        maxInFlight = max(maxInFlight, inFlight)
        defer { inFlight -= 1 }
        if holding {
            await withCheckedContinuation { continuation in
                held.append(continuation)
                arrivalWaiters.forEach { $0.resume() }
                arrivalWaiters = []
            }
        }
        applied.append(registration)
        if appliesThenFails { throw DepthError.offline }
    }

    func waitForAHeldRequest() async {
        guard held.isEmpty else { return }
        await withCheckedContinuation { arrivalWaiters.append($0) }
    }

    /// Lets every held request through, the most recent first.
    func releaseNewestFirst() {
        while let continuation = held.popLast() { continuation.resume() }
    }

    func stopHolding() {
        holding = false
        releaseNewestFirst()
    }
}

@MainActor
private final class FakeAuthorizer: NotificationAuthorizing {
    var current: NotificationAuthorization
    var grantOnRequest: Bool
    private(set) var requestCount = 0
    private(set) var registerCount = 0

    init(_ current: NotificationAuthorization, grantOnRequest: Bool = true) {
        self.current = current
        self.grantOnRequest = grantOnRequest
    }

    func status() async -> NotificationAuthorization { current }

    func request() async -> Bool {
        requestCount += 1
        current = grantOnRequest ? .authorized : .denied
        return grantOnRequest
    }

    func registerForRemoteNotifications() { registerCount += 1 }
}

private func isolatedPreferences() throws -> UserPreferences {
    let suite = "NotificationSettingsStoreTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    return UserPreferences(defaults: defaults)
}

private let token = Data(repeating: 0xAB, count: 32)
private let tokenHex = String(repeating: "ab", count: 32)

/// Preferences of a device that already registered `tier`, not off, for the Seahawks.
private func registeredPreferences(tier: NotificationTier) throws -> UserPreferences {
    let preferences = try isolatedPreferences()
    preferences.pushToken = tokenHex
    preferences.notificationTeamId = "seahawks"
    preferences.notificationTier = tier
    preferences.lastSyncedRegistration = "\(tokenHex)|seahawks=\(tier.rawValue)"
    return preferences
}

@MainActor
private func makeStore(
    authorizer: FakeAuthorizer,
    service: any PushSubscriptionServicing = RecordingSubscriptionService(),
    preferences: UserPreferences? = nil
) throws -> NotificationSettingsStore {
    NotificationSettingsStore(
        service: service, authorizer: authorizer,
        preferences: try preferences ?? isolatedPreferences(),
        bundleId: "com.cwharris.depth.staging", environment: "sandbox")
}

@MainActor @Test func tierDefaultsToBigMoments() throws {
    #expect(try makeStore(authorizer: FakeAuthorizer(.notDetermined)).tier == .bigMoments)
}

@MainActor @Test func enablingAsksOnceRegistersAndSyncsWhenTheTokenArrives() async throws {
    let service = RecordingSubscriptionService()
    let authorizer = FakeAuthorizer(.notDetermined)
    let store = try makeStore(authorizer: authorizer, service: service)

    #expect(await store.enable(teamId: "seahawks"))
    #expect(authorizer.requestCount == 1)
    #expect(authorizer.registerCount == 1)
    #expect(await service.registrations.isEmpty)

    await store.handleDeviceToken(token)
    #expect(
        await service.registrations == [
            PushRegistration(
                token: tokenHex, teams: ["seahawks": .bigMoments],
                bundleId: "com.cwharris.depth.staging", environment: "sandbox")
        ])
}

@MainActor @Test func aDeclinedSystemPromptRegistersNothing() async throws {
    let service = RecordingSubscriptionService()
    let authorizer = FakeAuthorizer(.notDetermined, grantOnRequest: false)
    let store = try makeStore(authorizer: authorizer, service: service)

    #expect(await store.enable(teamId: "seahawks") == false)
    #expect(authorizer.registerCount == 0)
    #expect(store.authorization == .denied)
    #expect(await service.registrations.isEmpty)
}

@MainActor @Test func changingTheTierSyncsTheNewValue() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(authorizer: FakeAuthorizer(.authorized), service: service)
    await store.setTeam("seahawks")
    await store.handleDeviceToken(token)
    await store.setTier(.everything, candidateTeamId: "bills")

    // The team named with the choice is the one notified about.
    #expect(
        await service.registrations.map(\.teams)
            == [["seahawks": .bigMoments], ["bills": .everything]])
}

@MainActor @Test func anUnchangedRegistrationIsNotSentAgain() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(authorizer: FakeAuthorizer(.authorized), service: service)
    await store.setTeam("seahawks")
    await store.handleDeviceToken(token)
    await store.refresh()
    await store.handleDeviceToken(token)
    #expect(await service.registrations.count == 1)
}

@MainActor @Test func aFailedSyncIsRetriedOnTheNextRefresh() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(authorizer: FakeAuthorizer(.authorized), service: service)
    await store.setTeam("seahawks")
    await service.setFailing(true)
    await store.handleDeviceToken(token)
    #expect(await service.registrations.isEmpty)

    await service.setFailing(false)
    await store.refresh()
    #expect(await service.registrations.count == 1)
}

@MainActor @Test func revokingPermissionInSystemSettingsSyncsOffAndKeepsTheChoice() async throws {
    let service = RecordingSubscriptionService()
    let authorizer = FakeAuthorizer(.authorized)
    let store = try makeStore(authorizer: authorizer, service: service)
    await store.setTeam("seahawks")
    await store.handleDeviceToken(token)

    authorizer.current = .denied
    await store.refresh()

    #expect(await service.registrations.map(\.teams) == [["seahawks": .bigMoments], [:]])
    #expect(store.tier == .bigMoments)
    #expect(authorizer.requestCount == 0)
}

@MainActor @Test func turningOffEverythingDropsBackToBigMoments() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(authorizer: FakeAuthorizer(.authorized), service: service)
    await store.setTeam("seahawks")
    await store.handleDeviceToken(token)
    await store.setTier(.everything, candidateTeamId: nil)
    await store.turnOffEverything(teamId: "seahawks")

    #expect(store.tier == .bigMoments)
    #expect(await service.registrations.last?.teams == ["seahawks": .bigMoments])
}

@MainActor @Test func turningOffEverythingForAnotherTeamKeepsTheLevel() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(
        authorizer: FakeAuthorizer(.authorized), service: service,
        preferences: registeredPreferences(tier: .everything))

    await store.turnOffEverything(teamId: "bills")

    #expect(store.tier == .everything)
    #expect(await service.registrations.isEmpty)
}

/// Builds that registered one team wrote `token|team|tier`. That marker must not count as
/// current, so an updated phone registers its set once.
@MainActor @Test func aMarkerFromAOneTeamBuildIsSentAgainOnce() async throws {
    let service = RecordingSubscriptionService()
    let preferences = try registeredPreferences(tier: .bigMoments)
    preferences.lastSyncedRegistration = "\(tokenHex)|seahawks|big_moments"
    let store = try makeStore(
        authorizer: FakeAuthorizer(.authorized), service: service, preferences: preferences)

    await store.refresh()
    await store.refresh()

    #expect(await service.registrations.map(\.teams) == [["seahawks": .bigMoments]])
}

@MainActor @Test func aNewFavoriteWhileOffSendsNothingMore() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(
        authorizer: FakeAuthorizer(.authorized), service: service,
        preferences: registeredPreferences(tier: .bigMoments))

    await store.setTier(.off, candidateTeamId: nil)
    await store.followFavorite("bills")

    #expect(await service.registrations.map(\.teams) == [[:]])
}

@Test func theMarkerDoesNotDependOnTeamOrder() {
    func registration(_ teams: [String: NotificationTier]) -> PushRegistration {
        PushRegistration(
            token: tokenHex, teams: teams, bundleId: "com.cwharris.depth.staging",
            environment: "sandbox")
    }
    let teams: [String: NotificationTier] = [
        "seahawks": .everything, "bills": .bigMoments, "jets": .bigMoments,
    ]
    #expect(
        registration(teams).marker
            == "\(tokenHex)|bills=big_moments,jets=big_moments,seahawks=everything")
    #expect(registration([:]).marker == "\(tokenHex)|")
}

/// The names and values the server function reads. A level is sent as its raw value.
@Test func aRegistrationEncodesTheServerFunctionsParameters() throws {
    let registration = PushRegistration(
        token: tokenHex, teams: ["seahawks": .everything, "bills": .bigMoments],
        bundleId: "com.cwharris.depth.staging", environment: "sandbox")
    let object = try #require(
        try JSONSerialization.jsonObject(
            with: JSONEncoder().encode(PushRegistrationParameters(registration)))
            as? [String: Any])

    #expect(Set(object.keys) == ["p_token", "p_teams", "p_bundle_id", "p_environment"])
    #expect(object["p_token"] as? String == tokenHex)
    #expect(
        object["p_teams"] as? [String: String]
            == ["seahawks": "everything", "bills": "big_moments"])
    #expect(object["p_bundle_id"] as? String == "com.cwharris.depth.staging")
    #expect(object["p_environment"] as? String == "sandbox")
}

/// Off must reach the server as an empty object; it rejects null and an array.
@Test func anEmptySetEncodesAsAnEmptyObject() throws {
    let registration = PushRegistration(
        token: tokenHex, teams: [:], bundleId: "com.cwharris.depth.staging",
        environment: "sandbox")
    let json = String(
        decoding: try JSONEncoder().encode(PushRegistrationParameters(registration)),
        as: UTF8.self)
    #expect(json.contains("\"p_teams\":{}"))
}

@MainActor @Test func pickingATierWhileUndeterminedAsksAndAdoptsTheCandidateTeam() async throws {
    let service = RecordingSubscriptionService()
    let authorizer = FakeAuthorizer(.notDetermined)
    let store = try makeStore(authorizer: authorizer, service: service)

    await store.setTier(.everything, candidateTeamId: "bills")
    await store.handleDeviceToken(token)

    #expect(authorizer.requestCount == 1)
    #expect(store.teamId == "bills")
    #expect(await service.registrations.last?.teams == ["bills": .everything])
}

@MainActor @Test func choosingOffWhileUndeterminedDoesNotAsk() async throws {
    let authorizer = FakeAuthorizer(.notDetermined)
    let store = try makeStore(authorizer: authorizer)
    await store.setTier(.off, candidateTeamId: "bills")
    #expect(authorizer.requestCount == 0)
    #expect(store.tier == .off)
}

@MainActor @Test func theChoiceSurvivesARelaunch() async throws {
    let preferences = try isolatedPreferences()
    let first = try makeStore(authorizer: FakeAuthorizer(.authorized), preferences: preferences)
    await first.setTeam("seahawks")
    await first.setTier(.everything, candidateTeamId: nil)

    let second = try makeStore(authorizer: FakeAuthorizer(.authorized), preferences: preferences)
    #expect(second.tier == .everything)
    #expect(second.teamId == "seahawks")
}

@MainActor @Test func choosingATierAfterADenialNeverAsksAgain() async throws {
    let authorizer = FakeAuthorizer(.denied)
    let store = try makeStore(authorizer: authorizer)

    await store.setTier(.everything, candidateTeamId: "bills")
    #expect(await store.enable(teamId: "bills") == false)

    #expect(authorizer.requestCount == 0)
    #expect(authorizer.registerCount == 0)
}

@MainActor @Test func choosingATierWhileDeniedSendsOffExactlyOnce() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(
        authorizer: FakeAuthorizer(.denied), service: service,
        preferences: registeredPreferences(tier: .bigMoments))

    await store.setTier(.everything, candidateTeamId: nil)
    await store.setTier(.bigMoments, candidateTeamId: nil)

    #expect(await service.registrations.map(\.teams) == [[:]])
    #expect(store.tier == .bigMoments)
}

@MainActor @Test func enablingMovesToTheTeamItIsGiven() async throws {
    let store = try makeStore(authorizer: FakeAuthorizer(.authorized))
    await store.setTeam("seahawks")

    #expect(await store.enable(teamId: "bills"))
    #expect(store.teamId == "bills")
}

@MainActor @Test func aNewFavoriteMovesTheRegistrationToIt() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(authorizer: FakeAuthorizer(.authorized), service: service)
    await store.setTeam("seahawks")
    await store.handleDeviceToken(token)

    await store.followFavorite("bills")
    await store.followFavorite("bills")

    #expect(store.teamId == "bills")
    #expect(
        await service.registrations.map(\.teams)
            == [["seahawks": .bigMoments], ["bills": .bigMoments]])
}

@MainActor @Test func aFirstFavoriteWithPermissionAlreadyGrantedAsksForAToken() async throws {
    let authorizer = FakeAuthorizer(.authorized)
    let store = try makeStore(authorizer: authorizer)

    await store.followFavorite("jets")

    #expect(authorizer.registerCount == 1)
}

@MainActor @Test func losingTheFavoriteTurnsNotificationsOff() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(authorizer: FakeAuthorizer(.authorized), service: service)
    await store.setTeam("seahawks")
    await store.handleDeviceToken(token)

    await store.followFavorite(nil)

    #expect(!store.isOn)
    #expect(await service.registrations.last?.teams == [:])
}

@MainActor @Test func turningBackOnRestoresTheLastLevel() async throws {
    let store = try makeStore(authorizer: FakeAuthorizer(.authorized))
    await store.setTier(.everything, candidateTeamId: "bills")

    await store.setOn(false, teamId: "bills")
    #expect(store.tier == .off)
    await store.setOn(true, teamId: "bills")
    #expect(store.tier == .everything)
}

@MainActor @Test func turningOnForTheFirstTimeChoosesBigMoments() async throws {
    let preferences = try isolatedPreferences()
    preferences.notificationTier = .off
    let store = try makeStore(authorizer: FakeAuthorizer(.authorized), preferences: preferences)

    await store.setOn(true, teamId: "bills")

    #expect(store.tier == .bigMoments)
    #expect(store.teamId == "bills")
}

@MainActor @Test func turningOffEverythingBeforeAnyRefreshSendsBigMoments() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(
        authorizer: FakeAuthorizer(.authorized), service: service,
        preferences: registeredPreferences(tier: .everything))

    await store.turnOffEverything(teamId: "seahawks")

    #expect(await service.registrations.map(\.teams) == [["seahawks": .bigMoments]])
    #expect(store.authorization == .authorized)
}

@MainActor @Test func aTokenStoredBeforePermissionWasAnsweredIsDiscardedUnsent() async throws {
    let service = RecordingSubscriptionService()
    let preferences = try registeredPreferences(tier: .everything)
    let store = try makeStore(
        authorizer: FakeAuthorizer(.notDetermined), service: service, preferences: preferences)

    await store.refresh()
    await store.setTeam("bills")

    #expect(await service.registrations.isEmpty)
    #expect(preferences.pushToken == nil)
    #expect(preferences.lastSyncedRegistration == nil)
    #expect(store.tier == .everything)
    #expect(preferences.notificationTeamId == "bills")
}

@MainActor @Test func choosingOffWhileAuthorizedSendsOff() async throws {
    let service = RecordingSubscriptionService()
    let store = try makeStore(
        authorizer: FakeAuthorizer(.authorized), service: service,
        preferences: registeredPreferences(tier: .bigMoments))

    await store.setTier(.off, candidateTeamId: nil)

    #expect(await service.registrations.map(\.teams) == [[:]])
}

@MainActor @Test func overlappingTierChangesReachTheServerOneAtATimeInOrder() async throws {
    let service = GatedSubscriptionService()
    let preferences = try registeredPreferences(tier: .bigMoments)
    let store = try makeStore(
        authorizer: FakeAuthorizer(.authorized), service: service, preferences: preferences)
    await service.hold()

    let first = Task { await store.setTier(.everything, candidateTeamId: nil) }
    await service.waitForAHeldRequest()
    let second = Task { await store.setTier(.off, candidateTeamId: nil) }
    while store.tier != .off { await Task.yield() }
    // Room for a second request to reach the server while the first is still held.
    for _ in 0..<50 { await Task.yield() }

    let pump = Task {
        while !Task.isCancelled {
            await service.releaseNewestFirst()
            await Task.yield()
        }
    }
    await first.value
    await second.value
    pump.cancel()

    #expect(await service.maxInFlight == 1)
    #expect(await service.applied.map(\.teams) == [["seahawks": .everything], [:]])
    #expect(preferences.lastSyncedRegistration == "\(tokenHex)|")
}

@MainActor @Test func aChangeRevertedWhileItsRequestIsInFlightIsSentAgain() async throws {
    let service = GatedSubscriptionService()
    let preferences = try registeredPreferences(tier: .bigMoments)
    let store = try makeStore(
        authorizer: FakeAuthorizer(.authorized), service: service, preferences: preferences)
    await service.hold()

    let first = Task { await store.setTier(.everything, candidateTeamId: nil) }
    await service.waitForAHeldRequest()
    let second = Task { await store.setTier(.bigMoments, candidateTeamId: nil) }
    while store.tier != .bigMoments { await Task.yield() }
    await service.stopHolding()
    await first.value
    await second.value

    #expect(await service.applied.last?.teams == ["seahawks": store.tier])
    #expect(preferences.lastSyncedRegistration == "\(tokenHex)|seahawks=big_moments")
}

@MainActor @Test func anAmbiguousFailureIsResentEvenWhenTheChoiceGoesBack() async throws {
    let service = GatedSubscriptionService()
    let preferences = try registeredPreferences(tier: .bigMoments)
    let store = try makeStore(
        authorizer: FakeAuthorizer(.authorized), service: service, preferences: preferences)

    await service.setAppliesThenFails(true)
    await store.setTier(.everything, candidateTeamId: nil)
    #expect(preferences.lastSyncedRegistration == nil)

    await service.setAppliesThenFails(false)
    await store.setTier(.bigMoments, candidateTeamId: nil)

    #expect(
        await service.applied.map(\.teams)
            == [["seahawks": .everything], ["seahawks": .bigMoments]])
    #expect(preferences.lastSyncedRegistration == "\(tokenHex)|seahawks=big_moments")
}

@Test func internalBuildsRegisterWithTheSandboxAndStoreBuildsWithProduction() {
    #expect(PushRegistration.apnsEnvironment(isInternalBuild: true) == "sandbox")
    #expect(PushRegistration.apnsEnvironment(isInternalBuild: false) == "production")
}

// MARK: - Teams followed beside the favorite

/// A phone that follows teams, with the switches the app reads while it runs.
@MainActor
private final class FollowingPhone {
    let service = RecordingSubscriptionService()
    let authorizer: FakeAuthorizer
    let preferences: UserPreferences
    let teams: FollowedTeamsStore
    var favorite: String?
    var countsPicks = true
    private(set) lazy var store = NotificationSettingsStore(
        service: service, authorizer: authorizer, preferences: preferences,
        bundleId: "com.cwharris.depth.staging", environment: "sandbox",
        followedTeams: { [unowned self] in countsPicks ? teams : nil },
        favoriteTeamId: { [unowned self] in favorite })

    init(
        _ authorization: NotificationAuthorization, favorite: String? = nil,
        grantOnRequest: Bool = true, hasToken: Bool = true
    ) throws {
        authorizer = FakeAuthorizer(authorization, grantOnRequest: grantOnRequest)
        preferences = try isolatedPreferences()
        teams = FollowedTeamsStore(preferences: preferences)
        self.favorite = favorite
        preferences.notificationTeamId = favorite
        if hasToken { preferences.pushToken = tokenHex }
    }

    func follow(_ teamId: String) async {
        teams.toggle(teamId, favorite: favorite)
        await store.followedTeamsChanged(asking: true)
    }

    func unfollow(_ teamId: String) async {
        teams.toggle(teamId, favorite: favorite)
        await store.followedTeamsChanged(asking: false)
    }

    func changeFavorite(to teamId: String?) async {
        favorite = teamId
        await store.followFavorite(teamId)
    }

    func sent() async -> [String: NotificationTier]? { await service.registrations.last?.teams }
}

@MainActor @Test func aFollowedTeamStartsOnBigMomentsBesideTheFavorite() async throws {
    let phone = try FollowingPhone(.authorized, favorite: "seahawks")
    await phone.store.setTier(.everything, candidateTeamId: "seahawks")
    await phone.follow("rams")
    #expect(await phone.sent() == ["seahawks": .everything, "rams": .bigMoments])
}

@MainActor @Test func aFollowedTeamThatIsOffStaysInTheFeedAndOutOfTheSet() async throws {
    let phone = try FollowingPhone(.authorized, favorite: "seahawks")
    await phone.follow("rams")
    await phone.store.setTier(.off, followedTeamId: "rams")
    #expect(await phone.sent() == ["seahawks": .bigMoments])
    #expect(phone.teams.scope(favorite: "seahawks") == .teams(["rams", "seahawks"]))
    #expect(phone.store.tier == .bigMoments)
}

@MainActor @Test func followingAgainStartsOnBigMomentsAgain() async throws {
    let phone = try FollowingPhone(.authorized)
    await phone.follow("rams")
    await phone.store.setTier(.everything, followedTeamId: "rams")
    await phone.unfollow("rams")
    #expect(await phone.sent() == [:])
    await phone.follow("rams")
    #expect(await phone.sent() == ["rams": .bigMoments])
}

@MainActor @Test func aDenialSendsNoTeamsAndKeepsEveryLevel() async throws {
    let phone = try FollowingPhone(.authorized, favorite: "seahawks")
    await phone.follow("rams")
    await phone.store.setTier(.everything, followedTeamId: "rams")
    phone.authorizer.current = .denied
    await phone.store.refresh()
    #expect(await phone.sent() == [:])
    phone.authorizer.current = .authorized
    await phone.store.refresh()
    #expect(await phone.sent() == ["seahawks": .bigMoments, "rams": .everything])
}

@MainActor @Test func teamsFollowedWithoutAFavoriteAskOnceAndRegister() async throws {
    let phone = try FollowingPhone(.notDetermined, hasToken: false)
    await phone.follow("rams")
    await phone.follow("bills")
    #expect(phone.authorizer.requestCount == 1)
    #expect(phone.authorizer.registerCount > 0)
    await phone.store.handleDeviceToken(token)
    #expect(await phone.sent() == ["rams": .bigMoments, "bills": .bigMoments])
}

@MainActor @Test func aRefusalOnTheFirstFollowKeepsTheTeam() async throws {
    let phone = try FollowingPhone(.notDetermined, grantOnRequest: false, hasToken: false)
    await phone.follow("rams")
    await phone.follow("bills")
    #expect(phone.store.authorization == .denied)
    #expect(phone.authorizer.requestCount == 1)
    #expect(phone.authorizer.registerCount == 0)
    #expect(phone.teams.picked == ["rams", "bills"])
}

@MainActor @Test func unfollowingAndTurningOffNeverAsk() async throws {
    let phone = try FollowingPhone(.notDetermined, hasToken: false)
    phone.teams.toggle("rams", favorite: nil)
    await phone.store.setTier(.off, followedTeamId: "rams")
    await phone.unfollow("rams")
    #expect(phone.authorizer.requestCount == 0)
}

@MainActor @Test func picksDoNotCountWhileTheirPageIsOff() async throws {
    let phone = try FollowingPhone(.authorized, favorite: "seahawks")
    await phone.follow("rams")
    phone.countsPicks = false
    await phone.store.refresh()
    #expect(await phone.sent() == ["seahawks": .bigMoments])
}

@MainActor @Test func losingTheFavoriteKeepsTheFollowedTeamsOn() async throws {
    let phone = try FollowingPhone(.authorized, favorite: "seahawks")
    await phone.follow("rams")
    await phone.changeFavorite(to: nil)
    #expect(await phone.sent() == ["rams": .bigMoments])
}

/// The favorite's own level must not stick to the team once it is only followed.
@MainActor @Test func aFormerFavoriteCanBeFollowedLikeAnyTeam() async throws {
    let phone = try FollowingPhone(.authorized, favorite: "seahawks")
    await phone.changeFavorite(to: nil)
    await phone.follow("seahawks")
    #expect(phone.store.level(of: "seahawks") == .bigMoments)
    #expect(await phone.sent() == ["seahawks": .bigMoments])
}

@MainActor @Test func aFollowedTeamThatBecomesTheFavoriteTakesTheFavoritesLevel() async throws {
    let phone = try FollowingPhone(.authorized, favorite: "seahawks")
    await phone.store.setTier(.off, candidateTeamId: "seahawks")
    await phone.follow("rams")
    await phone.changeFavorite(to: "rams")
    #expect(await phone.sent() == [:])
    // Off as the favorite, and back at its own level once it is only followed.
    await phone.changeFavorite(to: nil)
    #expect(await phone.sent() == ["rams": .bigMoments])
}

/// Having no favorite for a while is not a choice of Off.
@MainActor @Test func aFollowedTeamMadeTheFavoriteAfterAClearStaysOn() async throws {
    let phone = try FollowingPhone(.authorized, favorite: "seahawks")
    await phone.store.setTier(.everything, candidateTeamId: "seahawks")
    await phone.changeFavorite(to: nil)
    #expect(await phone.sent() == [:])
    await phone.follow("rams")
    await phone.changeFavorite(to: "rams")
    #expect(await phone.sent() == ["rams": .everything])
}

@MainActor @Test func turningOffEverythingChangesOnlyThatFollowedTeam() async throws {
    let phone = try FollowingPhone(.authorized, favorite: "seahawks")
    await phone.store.setTier(.everything, candidateTeamId: "seahawks")
    for id in ["rams", "bills"] {
        await phone.follow(id)
        await phone.store.setTier(.everything, followedTeamId: id)
    }
    await phone.store.turnOffEverything(teamId: "rams")
    #expect(
        await phone.sent()
            == ["seahawks": .everything, "rams": .bigMoments, "bills": .everything])
}
