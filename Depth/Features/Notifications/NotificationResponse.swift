import UserNotifications

/// What the app does with a notification the user acted on. Parsing is separate from
/// the delegate so it can be tested without a delivered notification, and the parsed
/// value is Sendable so it can cross from the delegate callback to the main actor.
enum NotificationResponse: Equatable, Sendable {
    case openTeam(teamId: String, eventIds: [String])
    case turnOffEverything(teamId: String)
    case ignore

    /// The category the sender puts on a notification that includes an Everything-tier
    /// event. Must match the sender's value exactly.
    static let everythingCategory = "EVERYTHING_TIER"
    static let turnOffEverythingAction = "TURN_OFF_EVERYTHING"

    static func parse(actionIdentifier: String, userInfo: [AnyHashable: Any])
        -> NotificationResponse
    {
        guard let teamId = userInfo["team_id"] as? String, !teamId.isEmpty else { return .ignore }
        if actionIdentifier == turnOffEverythingAction { return .turnOffEverything(teamId: teamId) }
        guard actionIdentifier == UNNotificationDefaultActionIdentifier else { return .ignore }
        let eventIds = (userInfo["event_ids"] as? [Any] ?? []).compactMap { $0 as? String }.filter {
            !$0.isEmpty
        }
        return .openTeam(teamId: teamId, eventIds: eventIds)
    }

    /// Carries the response out. Opening a team parks the request for the Depth Charts
    /// tab and selects that tab; several events open the Feed tab when there is one (`feed` is
    /// nil otherwise). The tab is selected because the tap can arrive while another tab is showing.
    @MainActor
    func perform(
        routes: TeamRouteStore, onboarding: OnboardingController,
        settings: NotificationSettingsStore, events: any AppEventsRecording,
        feed: FeedTabModel?
    ) async {
        switch self {
        case .openTeam(let teamId, let eventIds):
            if eventIds.count > 1, let feed {
                feed.request(teamId)
                events.record(.notificationOpened)
                onboarding.activeTab = .feed
                return
            }
            let route: TeamEventRoute? =
                eventIds.count == 1 ? .event(id: eventIds[0]) : (eventIds.isEmpty ? nil : .feed)
            routes.request(teamId: teamId, event: route)
            events.record(.notificationOpened)
            onboarding.activeTab = .depthCharts
        case .turnOffEverything(let teamId):
            await settings.turnOffEverything(teamId: teamId)
        case .ignore:
            break
        }
    }
}
