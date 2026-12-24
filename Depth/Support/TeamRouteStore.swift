import Foundation
import Observation

enum TeamEventRoute: Equatable, Sendable {
    case event(id: String)
    /// An event already in hand, so opening it needs no second read.
    case known(TeamEvent)
    /// The same, for a reader who asked to see its player on the field.
    case onField(TeamEvent)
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
    private(set) var requestedPlayerId: String?
    /// The request wants the team's field itself, so anything open over it is dropped.
    private(set) var requestedFieldReset = false
    /// Counts requests, for observers that need to know one arrived after it was consumed.
    private(set) var requestCount = 0

    func request(
        teamId: String, uniformId: String? = nil, event: TeamEventRoute? = nil,
        playerId: String? = nil, resetsField: Bool = false
    ) {
        requestedTeamId = teamId
        requestedUniformId = uniformId
        requestedEvent = event
        requestedPlayerId = playerId
        requestedFieldReset = resetsField
        requestCount += 1
    }

    /// Returns the pending team, uniform, event and player once, clearing the request.
    func consume() -> (
        teamId: String?, uniformId: String?, event: TeamEventRoute?, playerId: String?,
        resetsField: Bool
    ) {
        defer {
            requestedTeamId = nil
            requestedUniformId = nil
            requestedEvent = nil
            requestedPlayerId = nil
            requestedFieldReset = false
        }
        return (
            requestedTeamId, requestedUniformId, requestedEvent, requestedPlayerId,
            requestedFieldReset
        )
    }
}
