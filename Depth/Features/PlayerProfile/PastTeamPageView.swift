import SwiftUI

/// A team's depth chart page opened from a player's card or team row, on the season the
/// player last played there. It is pushed on the profile's own stack, so back returns to the
/// profile. It keeps its own `CurrentTeamStore`, so viewing a past team never recolors the
/// app's chrome.
struct PastTeamRoute: Identifiable, Hashable {
    let teamId: String
    let season: Int
    var id: String { "\(teamId)-\(season)" }
}

struct PastTeamPageView: View {
    let route: PastTeamRoute

    @Environment(\.dismiss) private var dismiss
    @State private var teamStore = CurrentTeamStore()

    var body: some View {
        TeamDetailView(
            viewModel: TeamDetailViewModel(
                teamId: route.teamId, repository: DepthEnvironment.repository,
                events: DepthEnvironment.appEvents),
            repository: DepthEnvironment.repository,
            preferences: DepthEnvironment.preferences,
            sessionStore: DepthEnvironment.authSessionStore,
            events: DepthEnvironment.appEvents,
            initialSeason: route.season,
            currentTeamStore: teamStore,
            // The page has no team switcher of its own; the control returns to the player.
            onOpenTeamSwitcher: { dismiss() },
            isPushed: true
        )
        // The page and its sheets take the past team's look, not the current team's.
        .environment(\.teamLook, teamStore.look)
        .task {
            let teams = (try? await DepthEnvironment.repository.teams()) ?? []
            teamStore.apply(teamId: route.teamId, from: teams)
        }
    }
}
