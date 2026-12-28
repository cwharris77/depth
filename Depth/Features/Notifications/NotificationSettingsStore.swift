import Foundation
import Observation

/// The device's notification choices and everything needed to keep the server's copy of
/// them current: the favorite and its tier, the teams followed beside it and theirs, the
/// APNs token and the system permission.
///
/// What is sent to the server is every team that is on, at its tier, while permission is
/// granted and no teams once it is denied, so revoking permission in system settings stops
/// delivery without discarding the choice. Nothing is sent before the permission question
/// is answered.
@MainActor
@Observable
final class NotificationSettingsStore {
    /// The level and id of the favorite team.
    private(set) var tier: NotificationTier
    private(set) var teamId: String?
    private(set) var authorization: NotificationAuthorization = .notDetermined

    @ObservationIgnored private let service: any PushSubscriptionServicing
    @ObservationIgnored private let authorizer: any NotificationAuthorizing
    @ObservationIgnored private let preferences: UserPreferences
    @ObservationIgnored private let bundleId: String
    @ObservationIgnored private let environment: String
    /// Holds the teams followed beside the favorite, or nil while they don't count.
    @ObservationIgnored private let followedTeams: @MainActor () -> FollowedTeamsStore?
    @ObservationIgnored private let favoriteTeamId: @MainActor () -> String?
    /// The one pass that is sending registrations, if any. See `sync()`.
    @ObservationIgnored private var sending: Task<Void, Never>?

    init(
        service: any PushSubscriptionServicing,
        authorizer: any NotificationAuthorizing,
        preferences: UserPreferences,
        bundleId: String,
        environment: String,
        followedTeams: @escaping @MainActor () -> FollowedTeamsStore? = { nil },
        favoriteTeamId: @escaping @MainActor () -> String? = { nil }
    ) {
        self.service = service
        self.authorizer = authorizer
        self.preferences = preferences
        self.bundleId = bundleId
        self.environment = environment
        self.followedTeams = followedTeams
        self.favoriteTeamId = favoriteTeamId
        tier = preferences.notificationTier
        teamId = preferences.notificationTeamId
    }

    /// Re-reads the system permission and brings the server up to date. Call on launch
    /// and whenever the app becomes active.
    func refresh() async {
        authorization = await authorizer.status()
        if authorization == .notDetermined, preferences.pushToken != nil {
            // This install has never registered for a token, so a stored one was restored
            // from a backup or device transfer and identifies a different install.
            preferences.pushToken = nil
            preferences.lastSyncedRegistration = nil
        }
        if authorization == .authorized, !activeTeams.isEmpty {
            // Tokens can change between launches; asking again is how a new one arrives.
            authorizer.registerForRemoteNotifications()
        }
        await sync()
    }

    /// Shows the system dialog if it has never been answered, then registers for a token.
    /// Returns whether notifications are now permitted.
    @discardableResult
    func enable(teamId candidate: String) async -> Bool {
        authorization = await authorizer.status()
        if authorization == .notDetermined {
            authorization = await authorizer.request() ? .authorized : .denied
        }
        guard authorization == .authorized else { return false }
        if teamId != candidate { adopt(teamId: candidate) }
        if tier == .off { adopt(tier: .bigMoments) }
        authorizer.registerForRemoteNotifications()
        await sync()
        return true
    }

    /// Whether notifications are chosen, whatever the system permission says.
    var isOn: Bool { tier != .off }

    /// Turns notifications on at the level they were last on at, or off. `teamId` is the
    /// team to notify about.
    func setOn(_ on: Bool, teamId: String?) async {
        await setTier(
            on ? preferences.lastActiveNotificationTier ?? .bigMoments : .off,
            candidateTeamId: teamId)
    }

    /// Keeps the notification team on the favorite team. Without a favorite only the teams
    /// followed beside it are left to notify about.
    func followFavorite(_ favoriteTeamId: String?) async {
        if let favoriteTeamId {
            if teamId != favoriteTeamId { adopt(teamId: favoriteTeamId) }
        } else if followedTeams() != nil {
            // The level waits for the next favorite. Storing off here would silence a
            // followed team that is made the favorite.
            adopt(teamId: nil)
        } else if tier != .off {
            adopt(tier: .off)
        }
        // A first team can arrive with permission already granted and no token yet. Even at
        // the same level, a new favorite can change which of the followed teams count.
        await refresh()
    }

    /// The level chosen for a followed team, whatever the system permission says.
    func level(of teamId: String) -> NotificationTier { pickedTiers[teamId] ?? tier }

    func setTier(_ newTier: NotificationTier, followedTeamId: String) async {
        followedTeams()?.setTier(newTier, for: followedTeamId)
        await followedTeamsChanged(asking: newTier != .off)
    }

    /// Brings the server up to date after a team was followed, unfollowed or given a level.
    /// `asking` shows the system dialog if it has never been answered.
    func followedTeamsChanged(asking: Bool) async {
        authorization = await authorizer.status()
        if asking, authorization == .notDetermined {
            authorization = await authorizer.request() ? .authorized : .denied
            // A first refusal has no token, so there is nothing to take back.
            guard authorization == .authorized else { return }
        }
        await refresh()
    }

    /// `candidateTeamId` is the team to notify about; without one the stored team stays.
    func setTier(_ newTier: NotificationTier, candidateTeamId: String?) async {
        adopt(tier: newTier)
        if newTier != .off {
            authorization = await authorizer.status()
            if authorization == .notDetermined, let team = candidateTeamId ?? teamId {
                await enable(teamId: team)
                return
            }
            if let candidateTeamId, teamId != candidateTeamId { adopt(teamId: candidateTeamId) }
            if authorization == .authorized { authorizer.registerForRemoteNotifications() }
        }
        await sync()
    }

    func setTeam(_ newTeamId: String) async {
        adopt(teamId: newTeamId)
        await sync()
    }

    /// The system delivered an APNs token.
    func handleDeviceToken(_ data: Data) async {
        preferences.pushToken = data.map { String(format: "%02x", $0) }.joined()
        await sync()
    }

    /// The "Turn off Everything" action on a notification about `teamId`. A notification can
    /// outlive a change of team, and then there is nothing left to turn off.
    func turnOffEverything(teamId notifiedTeamId: String) async {
        if let picked = pickedTiers[notifiedTeamId] {
            guard picked == .everything else { return }
            followedTeams()?.setTier(.bigMoments, for: notifiedTeamId)
        } else {
            guard notifiedTeamId == teamId, tier == .everything else { return }
            adopt(tier: .bigMoments)
        }
        await sync()
    }

    private func adopt(tier newTier: NotificationTier) {
        tier = newTier
        preferences.notificationTier = newTier
        if newTier != .off { preferences.lastActiveNotificationTier = newTier }
    }

    private func adopt(teamId newTeamId: String?) {
        teamId = newTeamId
        preferences.notificationTeamId = newTeamId
    }

    private var pickedTiers: [String: NotificationTier] {
        followedTeams()?.pickedTiers(favorite: favoriteTeamId()) ?? [:]
    }

    /// Every team that is on, at its level.
    private var activeTeams: [String: NotificationTier] {
        var teams = pickedTiers
        // A picked team's own level wins while a change of favorite is still arriving.
        if let teamId, teams[teamId] == nil { teams[teamId] = tier }
        return teams.filter { $0.value != .off }
    }

    /// What the server should hold right now. Nil without a token and while the permission
    /// question is unanswered. No teams are sent when all of them are off, when none is left
    /// or when permission is denied.
    private var desiredRegistration: PushRegistration? {
        guard let token = preferences.pushToken, authorization != .notDetermined else {
            return nil
        }
        return PushRegistration(
            token: token, teams: authorization == .authorized ? activeTeams : [:],
            bundleId: bundleId, environment: environment)
    }

    /// Brings the server up to date with the current choice and system permission, and
    /// returns once that is done or has failed. The permission is read here so that no
    /// caller can sync from a value read earlier or never read at all.
    ///
    /// At most one request is in flight. A call that arrives during one waits for the
    /// running pass, which keeps sending until what it last sent is what is wanted.
    private func sync() async {
        authorization = await authorizer.status()
        if let sending {
            await sending.value
            return
        }
        let pass = Task {
            await sendUntilCurrent()
            // Cleared in the same main-actor turn as the loop's last check, so a caller
            // never waits on a pass that has already decided to stop.
            sending = nil
        }
        sending = pass
        await pass.value
    }

    /// The marker is cleared before each request and written only after it succeeds: a
    /// request with an unknown outcome leaves no marker, so the next sync sends again
    /// whatever the choice is by then. A failure is not retried here unless the wanted
    /// registration changed in the meantime; the next refresh retries it.
    private func sendUntilCurrent() async {
        var lastSent: PushRegistration?
        while let wanted = desiredRegistration, wanted != lastSent,
            preferences.lastSyncedRegistration != wanted.marker
        {
            preferences.lastSyncedRegistration = nil
            lastSent = wanted
            do {
                try await service.register(wanted)
                preferences.lastSyncedRegistration = wanted.marker
            } catch {
                // Best-effort: the choice is kept locally and re-sent on the next refresh.
            }
        }
    }
}
