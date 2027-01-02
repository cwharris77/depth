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
        // Native controls inside the destination take the same mark the root tab bar would.
        .tint(tint)
        .task {
            let teams = (try? await DepthEnvironment.repository.teams()) ?? []
            guard !Task.isCancelled else { return }
            // TeamDetailView may have published the active kit before the teams read returns;
            // `apply` would overwrite it with the base color, or nil on a failed lookup.
            let published = teamStore.colors
            teamStore.apply(teamId: route.teamId, from: teams)
            if let published { teamStore.refine(colors: published) }
        }
    }

    private var tint: Color {
        teamStore.colors.map {
            let mark = TeamSurfaces.mark($0)
            return Color(hex: teamStore.look?.artGlyph(mark) ?? mark)
        } ?? DesignTokens.Colors.accent
    }
}
