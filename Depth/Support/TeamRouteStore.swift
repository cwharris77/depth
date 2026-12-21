import Foundation
import Observation

enum TeamEventRoute: Equatable, Sendable {
    case event(id: String)
    case feed
}

// A pending "show this team's depth chart" request, handed between tabs. The uniform
// archive's uniform page can ask for a team the Depth Charts tab isn't currently on, and the
// two tabs have no view-tree relationship to pass it through — RootTabView switches the
// selected tab, this store carries which team (and optionally which uniform to select).
//
// Deliberately one nullable field and not a general router: the app has two cross-tab
// destinations (this and CompareRouteStore), each with its own store.
// `consume()` rather than a plain read so the request can't fire a second time when
// DepthChartsTab re-renders for an unrelated reason.
@MainActor
@Observable
final class TeamRouteStore {
    private(set) var requestedTeamId: String?
    private(set) var requestedUniformId: String?
    private(set) var requestedEvent: TeamEventRoute?
    /// A past season to open the team's page on, e.g. a player's last year there.
    private(set) var requestedSeason: Int?

    func request(
        teamId: String, uniformId: String? = nil, event: TeamEventRoute? = nil,
        season: Int? = nil
    ) {
        requestedTeamId = teamId
        requestedUniformId = uniformId
        requestedEvent = event
        requestedSeason = season
    }

    /// Returns the pending team, uniform, event and season once, clearing the request.
    func consume() -> (
        teamId: String?, uniformId: String?, event: TeamEventRoute?, season: Int?
    ) {
        defer {
            requestedTeamId = nil
            requestedUniformId = nil
            requestedEvent = nil
            requestedSeason = nil
        }
        return (requestedTeamId, requestedUniformId, requestedEvent, requestedSeason)
    }
}
