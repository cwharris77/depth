import Foundation
import Supabase
import Synchronization
import Testing

@testable import Depth

#if UITEST_FIXTURES
    @Test @MainActor func fixtureAuthRestoresAndSignsOutSeededUser() async throws {
        let service = FixtureAuthService(arguments: ["UI_TESTING_AUTH_SIGNED_IN"])
        let store = AuthSessionStore(service: service)
        store.start()
        await store.waitForRestore()
        #expect(store.user?.email == "fixture@example.com")
        try await store.signOut()
        #expect(store.user == nil)
        await #expect(throws: DepthAuthError.unauthenticated) {
            try await service.refreshSession()
        }
    }

    @Test func fixtureAuthInjectsOfflineAndExpiredCode() async throws {
        let email = "fixture@example.com"
        let offline = FixtureAuthService(arguments: ["UI_TESTING_AUTH_ERROR=offline"])
        await #expect(throws: DepthAuthError.offline) {
            try await offline.sendEmailOtp(to: email, shouldCreateUser: true)
        }

        let expired = FixtureAuthService(arguments: ["UI_TESTING_AUTH_ERROR=expiredCode"])
        try await expired.sendEmailOtp(to: email, shouldCreateUser: true)
        await #expect(throws: DepthAuthError.expiredCode) {
            try await expired.verifyEmailOtp(email: email, code: "246802")
        }
        #expect(await expired.currentUser() == nil)
    }
#endif

// Deterministic feature-state tests. Authorization itself remains covered by the real
// local Supabase actor-matrix and Edge Function suites; these prove UI recovery contracts.
private actor FakeAuthService: DepthAuthServicing {
    var sentEmails: [(String, Bool)] = []
    var verifiedCodes: [(String, String)] = []
    var sendError: DepthAuthError?
    var verifyError: DepthAuthError?
    var refreshError: DepthAuthError?
    var deletionError: DepthAuthError?
    var signedOut = false
    var sendCalls = 0
    var deletionCalls = 0
    let user = DepthUser(id: UUID(), email: "owner@example.com")

    func sessionChanges() -> AsyncStream<DepthUser?> {
        AsyncStream { continuation in
            continuation.yield(nil)
            continuation.finish()
        }
    }

    func currentUser() -> DepthUser? { nil }

    func sendEmailOtp(to email: String, shouldCreateUser: Bool) throws {
        sendCalls += 1
        if let sendError { throw sendError }
        sentEmails.append((email, shouldCreateUser))
    }

    func verifyEmailOtp(email: String, code: String) throws -> DepthUser {
        if let verifyError { throw verifyError }
        verifiedCodes.append((email, code))
        return user
    }

    func refreshSession() throws -> DepthUser {
        if let refreshError { throw refreshError }
        return user
    }

    func signOut() { signedOut = true }

    func deleteAccount() throws {
        deletionCalls += 1
        if let deletionError { throw deletionError }
    }

    func setVerifyError(_ error: DepthAuthError?) { verifyError = error }
    func setSendError(_ error: DepthAuthError?) { sendError = error }
    func setRefreshError(_ error: DepthAuthError?) { refreshError = error }
    func setDeletionError(_ error: DepthAuthError?) { deletionError = error }
    func sentEmailValues() -> [(String, Bool)] { sentEmails }
    func verifiedCodeValues() -> [(String, String)] { verifiedCodes }
    func didSignOut() -> Bool { signedOut }
    func sendCallCount() -> Int { sendCalls }
    func deletionCallCount() -> Int { deletionCalls }
}

private actor AsyncCounter {
    private var count = 0
    func increment() { count += 1 }
    func value() -> Int { count }
}

/// Hand-advanced clock for the resend-cooldown assertions. The view models
/// take `now` as a `@Sendable` closure, so the date lives behind a lock rather than in
/// a captured `var`.
private final class TestClock: Sendable {
    private let date: Mutex<Date>

    init(_ start: Date) { date = Mutex(start) }

    var now: Date { date.withLock { $0 } }

    func set(_ newValue: Date) { date.withLock { $0 = newValue } }
}

@Test @MainActor func authRejectsInvalidEmailBeforeNetwork() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let model = AuthFlowViewModel(service: service, sessionStore: store)
    model.email = "not-an-email"

    await model.sendCode()

    #expect(model.error == .invalidEmail)
    #expect(await service.sentEmailValues().isEmpty)
}

@Test @MainActor func authNormalizesEmailAndEnforcesResendTimer() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let now = Date(timeIntervalSince1970: 100)
    let model = AuthFlowViewModel(service: service, sessionStore: store, now: { now })
    model.email = " Owner@Example.COM "

    await model.sendCode()
    await model.sendCode()

    #expect(model.step == .code)
    #expect(await service.sentEmailValues().map(\.0) == ["owner@example.com"])
    #expect(model.resendAvailableAt == now.addingTimeInterval(60))
}

@Test func otpCooldownMapsToWaitAMomentMessage() {
    let cooldown = AuthError.api(
        message: "For security purposes, you can only request this after 18 seconds.",
        errorCode: .overEmailSendRateLimit,
        underlyingData: Data(),
        underlyingResponse: HTTPURLResponse(
            url: URL(string: "https://example.supabase.co/auth/v1/otp")!,
            statusCode: 429,
            httpVersion: nil,
            headerFields: nil
        )!
    )

    #expect(SupabaseDepthAuthService.map(cooldown) == .rateLimited(retryAfterSeconds: 19))
}

@Test @MainActor func serverCooldownRecoversOnCodeStepAndBlocksAnotherSend() async {
    let service = FakeAuthService()
    await service.setSendError(.rateLimited(retryAfterSeconds: 19))
    let store = AuthSessionStore(service: service)
    let now = Date(timeIntervalSince1970: 100)
    let model = AuthFlowViewModel(service: service, sessionStore: store, now: { now })
    model.email = "owner@example.com"

    await model.sendCode()
    await model.sendCode()

    #expect(model.step == .code)
    #expect(model.error == nil)
    #expect(model.resendAvailableAt == Date(timeIntervalSince1970: 119))
    #expect(!model.canResend(at: Date(timeIntervalSince1970: 118)))
    #expect(model.canResend(at: Date(timeIntervalSince1970: 119)))
    #expect(await service.sendCallCount() == 1)

    model.code = "123456"
    #expect(await model.verifyCode())
}

// the test account is recognized by email so the typed code is treated
// as its password instead of an emailed OTP. Matching must be normalized and exact — a
// lookalike domain must not accidentally take the password path.
@Test func reviewDemoAccountMatchesOnlyTheReviewerEmail() {
    #expect(ReviewDemoAccount.matches("sticksdemo@cooper-harris.site"))
    #expect(ReviewDemoAccount.matches(" SticksDemo@Cooper-Harris.Site "))
    #expect(!ReviewDemoAccount.matches("owner@example.com"))
    #expect(!ReviewDemoAccount.matches("sticksdemo@cooper-harris.site.evil.com"))
}

// The demo path relies on GoTrue's wrong-password response reading as a bad code so the
// the user sees the same "check the code and try again" error as a bad OTP.
@Test func wrongPasswordSignInMapsToInvalidCode() {
    let invalidCredentials = NSError(
        domain: "GoTrue",
        code: 0,
        userInfo: [NSLocalizedDescriptionKey: "Invalid login credentials"]
    )

    #expect(SupabaseDepthAuthService.map(invalidCredentials) == .invalidCode)
}

@Test @MainActor func expiredOtpKeepsRetryableCodeState() async {
    let service = FakeAuthService()
    await service.setVerifyError(.expiredCode)
    let store = AuthSessionStore(service: service)
    let model = AuthFlowViewModel(service: service, sessionStore: store)
    model.email = "owner@example.com"
    await model.sendCode()
    model.code = "123456"

    #expect(await model.verifyCode() == false)
    #expect(model.step == .code)
    #expect(model.code == "123456")
    #expect(model.error == .expiredCode)
    #expect(store.user == nil)
}

@Test @MainActor func verifiedOtpUpdatesSessionWithoutLeavingPublicFlow() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let model = AuthFlowViewModel(service: service, sessionStore: store)
    model.email = "owner@example.com"
    await model.sendCode()
    model.code = "123456"

    #expect(await model.verifyCode())
    #expect(store.user?.email == "owner@example.com")
    #expect(await service.verifiedCodeValues().map(\.1) == ["123456"])
}

@Test @MainActor func expiredSessionClearsPrivateIdentity() async {
    let service = FakeAuthService()
    await service.setRefreshError(.unauthenticated)
    let store = AuthSessionStore(service: service)
    store.accept(DepthUser(id: UUID(), email: "owner@example.com"))

    await store.refresh()

    #expect(store.user == nil)
}

// `waitForRestore()` keeps `user` nil during restoration so the favorite tier does not
// for the whole restore window, so a caller that reads it early reports a signed-in
// launch as signed out. These prove a parked caller resumes *after* the session settles
// and therefore sees the real user — and that an already-settled store never parks.

@Test @MainActor func waitForRestoreReturnsImmediatelyOnceTheSessionHasSettled() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    await store.refresh()
    #expect(!store.isRestoring)

    await store.waitForRestore()

    #expect(store.user?.email == "owner@example.com")
}

@Test @MainActor func waitForRestoreResumesWithTheRestoredUserRatherThanNil() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    #expect(store.isRestoring)
    let observed = Task { @MainActor in
        await store.waitForRestore()
        return store.user?.email
    }
    await Task.yield()

    await store.refresh()

    #expect(await observed.value == "owner@example.com")
    #expect(!store.isRestoring)
}

@Test @MainActor func acceptedSessionReleasesParkedRestoreWaiters() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let observed = Task { @MainActor in
        await store.waitForRestore()
        return store.user?.email
    }
    await Task.yield()

    store.accept(DepthUser(id: UUID(), email: "accepted@example.com"))

    #expect(await observed.value == "accepted@example.com")
    #expect(!store.isRestoring)
}

@Test @MainActor func deletionFailureKeepsSessionAndPrivateData() async {
    let service = FakeAuthService()
    await service.setDeletionError(.deletionFailed(correlationId: "support-123"))
    let store = AuthSessionStore(service: service)
    store.accept(service.user)
    let cleanupCount = AsyncCounter()
    let model = AccountDeletionViewModel(
        email: "owner@example.com",
        service: service,
        sessionStore: store,
        clearPrivateData: { await cleanupCount.increment() }
    )
    await model.requestFreshCode()
    model.code = "123456"

    #expect(await model.confirmDeletion() == false)
    #expect(store.user != nil)
    #expect(await cleanupCount.value() == 0)
    #expect(model.error == .deletionFailed(correlationId: "support-123"))
}

@Test @MainActor func deletionCodeRequestEnforcesResendTimer() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let now = Date(timeIntervalSince1970: 100)
    let model = AccountDeletionViewModel(
        email: "owner@example.com",
        service: service,
        sessionStore: store,
        now: { now }
    )

    await model.requestFreshCode()
    await model.requestFreshCode()

    #expect(await service.sentEmailValues().map(\.0) == ["owner@example.com"])
    #expect(model.resendAvailableAt == now.addingTimeInterval(60))
}

@Test @MainActor func failedDeletionReauthenticationNeverCallsFunction() async {
    let service = FakeAuthService()
    await service.setVerifyError(.expiredCode)
    let store = AuthSessionStore(service: service)
    store.accept(service.user)
    let model = AccountDeletionViewModel(
        email: "owner@example.com",
        service: service,
        sessionStore: store
    )
    await model.requestFreshCode()
    model.code = "123456"

    #expect(await model.confirmDeletion() == false)
    #expect(store.user != nil)
    #expect(model.error == .expiredCode)
    #expect(await service.deletionCallCount() == 0)
}

@Test @MainActor func confirmedDeletionSignsOutAndCleansPrivateData() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    store.accept(service.user)
    let cleanupCount = AsyncCounter()
    let model = AccountDeletionViewModel(
        email: "owner@example.com",
        service: service,
        sessionStore: store,
        clearPrivateData: { await cleanupCount.increment() }
    )
    await model.requestFreshCode()
    model.code = "123456"

    #expect(await model.confirmDeletion())
    #expect(store.user == nil)
    #expect(await cleanupCount.value() == 1)
    #expect(await service.didSignOut())
}

@Test func persistedOverrideProjectionReranksPlayersAndKeepsRosterAdditions() {
    let colors = TeamColors(
        primary: "#000000",
        secondary: "#111111",
        accent: "#222222"
    )
    let formation = TeamFormation(
        season: 2025,
        rank: 1,
        unit: .offense,
        alignment: "SHOTGUN",
        personnel: "11",
        pct: 64
    )
    let snapshot = TeamSnapshot(
        team: Team(
            id: "test",
            city: "Test",
            name: "Team",
            abbrev: "TST",
            conference: "AFC",
            division: "West",
            colors: colors,
            logo: nil,
            logoDark: nil
        ),
        players: [
            Player(id: "a", position: .qb, depthRank: 1, number: 10),
            Player(id: "b", position: .qb, depthRank: 2, number: 20),
            Player(id: "new", position: .qb, depthRank: 3, number: 30),
        ],
        specialTeams: [],
        uniforms: [],
        formations: [formation]
    )

    let projected = applyingDepthOverrides(
        to: snapshot,
        orders: [.qb: ["removed", "b", "a"]]
    )
    let quarterbacks = projected.players.filter { $0.position == .qb }.sorted(by: byDepthOrder)

    #expect(quarterbacks.map(\.id) == ["b", "a", "new"])
    #expect(quarterbacks.map(\.depthRank) == [1, 2, 3])
    #expect(quarterbacks.map(\.order) == [0, 1, 2])
    #expect(projected.formations == [formation])
}

@Test func rerankedPlayersPreservesProfileFieldsAndStatus() {
    // the projection must carry every profile field through the rebuild — a
    // partial reconstruction silently wiped college/bio/vitals (the card opened from a
    // team with a custom order showed them blank).
    let college = Player(
        id: "c", position: .qb, depthRank: 1, number: 7, status: .starter,
        age: 24, college: "Georgia", experience: 2, height: "6'2\"", weight: 215,
        bio: "Chip off the old block", photoUrl: "https://example.com/c.jpg"
    )
    let backup = Player(id: "b", position: .qb, depthRank: 2, number: 12, status: .backup)

    let reranked = rerankedPlayers([backup, college])

    #expect(reranked.map(\.id) == ["b", "c"])
    #expect(reranked[0].status == .starter)
    #expect(reranked[1].status == .backup)
    #expect(reranked[1].college == "Georgia")
    #expect(reranked[1].bio == "Chip off the old block")
    #expect(reranked[1].age == 24)
    #expect(reranked[1].height == "6'2\"")
    #expect(reranked[1].weight == 215)
    #expect(reranked[1].photoUrl == "https://example.com/c.jpg")
}

@Test func rerankedPlayersPreservesRookieAndInjuredStatus() {
    // Web's statusForRank keeps rookie/injured regardless of the new rank.
    let rookie = Player(id: "r", position: .qb, depthRank: 3, number: 15, status: .rookie)
    let injured = Player(
        id: "i", position: .qb, depthRank: 2, number: 9, status: .injured,
        injuryDesignation: "Doubtful")

    let reranked = rerankedPlayers([rookie, injured])

    #expect(reranked[0].status == .rookie)
    #expect(reranked[1].status == .injured)
    #expect(reranked[1].injuryDesignation == "Doubtful")
}

@Test func rerankedPlayersCapsRankAtThree() {
    // Mirrors web: depthRank is capped 1..3, deeper slots read as "reserve".
    let players = (0..<5).map { Player(id: "p\($0)", position: .qb, depthRank: $0 + 1, number: $0) }

    let reranked = rerankedPlayers(players)

    #expect(reranked.map(\.depthRank) == [1, 2, 3, 3, 3])
    #expect(reranked.map(\.order) == [0, 1, 2, 3, 4])
}

// the field-name presentation is a permanent, persisted preference. The same
// defaults key must survive a relaunch so a user's chosen style isn't lost, and every
// style must round-trip through the storage the Settings picker and the field share.
// Uses an isolated UserDefaults suite so
// the test never touches the app's real storage.
struct FieldNameModePreferenceTests {
    @Test func selectedStylePersistsAcrossStorageRecreation() {
        let suiteName = "FieldNameModePreferenceTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!

        // A user picks "No Names"; the picker writes through the shared AppStorage key.
        defaults.set(FieldNameMode.off.rawValue, forKey: FieldNameMode.storageKey)
        // Relaunch: a brand-new defaults handle reads back exactly what was stored —
        // same suite, same persisted plist.
        let relaunched = UserDefaults(suiteName: suiteName)!
        #expect(
            FieldNameMode(rawValue: relaunched.string(forKey: FieldNameMode.storageKey) ?? "")
                == .off)

        // Every style round-trips, not just one.
        for mode in FieldNameMode.allCases {
            relaunched.set(mode.rawValue, forKey: FieldNameMode.storageKey)
            let reread = UserDefaults(suiteName: suiteName)!
            #expect(
                FieldNameMode(rawValue: reread.string(forKey: FieldNameMode.storageKey) ?? "")
                    == mode)
        }

        defaults.removePersistentDomain(forName: suiteName)
    }

    @Test func storageKeyValueIsStableSoExistingChoicesSurvivePromotion() {
        // The persisted key remains "betaFieldNameMode" so existing stored values survive.
        // promotes the control without renaming it so a tester's existing stored value
        // keeps applying. If this ever changes, existing users silently reset to the
        // default (.callouts) — a migration would be required first.
        #expect(FieldNameMode.storageKey == "betaFieldNameMode")
    }
}

// the cooldown is email-wide, so it also blocks the first send to a newly
// typed address. It must say so — the email step renders no countdown of its own when
// the button is the only affordance, and a silent return read as a dead button.
@Test @MainActor func resendCooldownSurfacesTheWaitInsteadOfSwallowingTheTap() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let clock = TestClock(Date(timeIntervalSince1970: 100))
    let model = AuthFlowViewModel(
        service: service, sessionStore: store, now: { clock.now })
    model.email = "owner@example.com"
    await model.sendCode()
    model.editEmail()

    // A different address, still inside the 60s cooldown.
    model.email = "owner+1@example.com"
    clock.set(Date(timeIntervalSince1970: 130))
    await model.sendCode()

    #expect(model.error == .rateLimited(retryAfterSeconds: 30))
    #expect(model.step == .email)
    #expect(await service.sendCallCount() == 1)

    // Once it expires the same tap goes through.
    clock.set(Date(timeIntervalSince1970: 160))
    await model.sendCode()

    #expect(model.error == nil)
    #expect(model.step == .code)
    #expect(
        await service.sentEmailValues().map(\.0) == ["owner@example.com", "owner+1@example.com"])
}

@Test @MainActor func resendWaitCountsWholeSecondsAndNeverReadsZero() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let now = Date(timeIntervalSince1970: 100)
    let model = AuthFlowViewModel(service: service, sessionStore: store, now: { now })

    #expect(model.resendWait(at: now) == nil)

    model.email = "owner@example.com"
    await model.sendCode()

    #expect(model.resendWait(at: now) == 60)
    #expect(model.resendWait(at: Date(timeIntervalSince1970: 130.4)) == 30)
    #expect(model.resendWait(at: Date(timeIntervalSince1970: 159.9)) == 1)
    #expect(model.resendWait(at: Date(timeIntervalSince1970: 160)) == nil)
}

@Test @MainActor func signingInAgainStartsOverButKeepsTheWait() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let now = Date(timeIntervalSince1970: 100)
    let model = AuthFlowViewModel(service: service, sessionStore: store, now: { now })
    model.email = "owner@example.com"
    await model.sendCode()
    model.startOverIfFinished()
    #expect(model.step == .code, "an unfinished sign-in keeps its place")

    model.code = "123456"
    #expect(await model.verifyCode())
    model.startOverIfFinished()
    #expect(model.step == .email && model.code.isEmpty && !model.hasPendingCode)
    #expect(model.resendWait(at: now) == 60)
    await model.sendCode()
    #expect(model.error == .rateLimited(retryAfterSeconds: 60))
}

// the rateLimited recovery jumps to the code step because a code may already
// be waiting — but only for the address that code was sent to. After switching emails
// that step would claim a send that never happened.
@Test @MainActor func serverCooldownOnANewEmailStaysOnTheEmailStep() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let clock = TestClock(Date(timeIntervalSince1970: 100))
    let model = AuthFlowViewModel(
        service: service, sessionStore: store, now: { clock.now })
    model.email = "owner@example.com"
    await model.sendCode()
    model.editEmail()

    clock.set(Date(timeIntervalSince1970: 200))
    await service.setSendError(.rateLimited(retryAfterSeconds: 19))
    model.email = "owner+1@example.com"
    await model.sendCode()

    #expect(model.step == .email)
    #expect(model.error == .rateLimited(retryAfterSeconds: 19))
    #expect(model.resendAvailableAt == Date(timeIntervalSince1970: 219))
}

// Back from "Use a different email" returns to the code already sent, with the typed
// digits intact, and sends nothing new.
@Test @MainActor func backFromDifferentEmailRestoresThePendingCode() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let clock = TestClock(Date(timeIntervalSince1970: 100))
    let model = AuthFlowViewModel(
        service: service, sessionStore: store, now: { clock.now })
    #expect(model.canReturnToCode == false)

    model.email = "owner@example.com"
    await model.sendCode()
    model.code = "123"
    model.editEmail()
    model.email = "owner+1@example.com"
    clock.set(Date(timeIntervalSince1970: 130))

    #expect(model.canReturnToCode)
    model.returnToCode()

    #expect(model.step == .code)
    #expect(model.email == "owner@example.com")
    #expect(model.code == "123")
    #expect(model.error == nil)
    #expect(model.resendAvailableAt == Date(timeIntervalSince1970: 160))
    #expect(await service.sendCallCount() == 1)
}

// Re-entering the address the pending code went to, inside the cooldown, continues to
// that code instead of reporting a wait or implying a new send.
@Test @MainActor func reenteringThePendingEmailDuringCooldownContinuesToItsCode() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let clock = TestClock(Date(timeIntervalSince1970: 100))
    let model = AuthFlowViewModel(
        service: service, sessionStore: store, now: { clock.now })
    model.email = "owner@example.com"
    await model.sendCode()
    model.editEmail()

    model.email = " Owner@Example.com "
    clock.set(Date(timeIntervalSince1970: 130))
    #expect(model.hasPendingCode)
    await model.sendCode()

    #expect(model.step == .code)
    #expect(model.error == nil)
    #expect(model.resendAvailableAt == Date(timeIntervalSince1970: 160))
    #expect(await service.sendCallCount() == 1)
}

// A new send replaces the previous code, so digits typed for the old one are cleared.
@Test @MainActor func newCodeSendClearsDigitsTypedForTheOldOne() async {
    let service = FakeAuthService()
    let store = AuthSessionStore(service: service)
    let clock = TestClock(Date(timeIntervalSince1970: 100))
    let model = AuthFlowViewModel(
        service: service, sessionStore: store, now: { clock.now })
    model.email = "owner@example.com"
    await model.sendCode()
    model.code = "123"
    model.editEmail()

    model.email = "owner+1@example.com"
    clock.set(Date(timeIntervalSince1970: 160))
    await model.sendCode()

    #expect(model.step == .code)
    #expect(model.code == "")
}

@Test func otpErrorCopyDoesNotClaimTheCodeExpired() {
    #expect(
        DepthAuthError.expiredCode.message
            == "This code is incorrect or expired. Request a new one.")
}
