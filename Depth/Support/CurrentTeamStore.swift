import Foundation
import Observation

// App-wide current-team colors. DepthChartsTab — the
// owner of the current team — publishes the active kit's colors here, and the root TabView,
// Stats, and Schedule read them, so a kit change reaches every surface the instant the
// roster page resolves it, with no separate cross-page cache to keep in sync.
//
// Publishes the kit's three real jersey colors rather than one pre-picked hex:
// each consumer asks TeamSurfaces for the surface it is painting, instead of every caller
// receiving one color that had to be legible everywhere at once. That single-hex shape is
// what `uiAccent` was, and why it drifted into 63 invented hues — see
// the ring color, fill color, and readable text color are kept together.
//
// `apply` is the team-switch fallback (the base curated color, known immediately
// from the team list). `refine` is called by TeamDetailView once it resolves the actively
// picked kit.
@MainActor
@Observable
final class CurrentTeamStore {
    /// The current kit's jersey colors, or nil until a team resolves.
    private(set) var colors: JerseyColors?
    /// The current team's id, so the uniform look can pick its stripe.
    private(set) var teamId: String?

    /// The uniform look for the current team, or nil with the flag off or before a team
    /// resolves.
    var look: TeamLook? {
        guard DepthEnvironment.featureFlags.isEnabled(.uniformLook), let colors else { return nil }
        return TeamLook(colors: colors, teamId: teamId)
    }

    func apply(teamId: String?, from teams: [Team]) {
        self.teamId = teamId
        colors = teams.first(where: { $0.id == teamId })?.colors.jersey
    }

    /// Refines the published colors to the actively-selected kit. Called whenever
    /// TeamDetailView's resolved `fieldColors` (or the base team color, absent a kit pick)
    /// changes for the current team.
    func refine(colors newColors: JerseyColors) {
        colors = newColors
    }

    /// The look of the page showing in the Depth Charts tab, which is another team's on a
    /// past team's page. RootTabView matches the tab bar's backing to it.
    var visiblePageLook: TeamLook? { pageLooks.last?.look }

    // A subpage can publish while its enclosing page is still mounted.
    private var pageLooks: [(owner: UUID, look: TeamLook?)] = []

    func showPage(look: TeamLook?, from owner: UUID) {
        hidePage(from: owner)
        pageLooks.append((owner, look))
        clearField()
    }

    func updatePage(look: TeamLook?, from owner: UUID) {
        guard let index = pageLooks.firstIndex(where: { $0.owner == owner }) else { return }
        pageLooks[index].look = look
    }

    func hidePage(from owner: UUID) {
        pageLooks.removeAll { $0.owner == owner }
    }

    /// The painted field showing in the Depth Charts tab, or nil when that tab shows anything
    /// else. RootTabView carries it on behind the tab bar.
    private(set) var fieldUnderTabBar: FieldUnderTabBar?
    /// The view that published `fieldUnderTabBar`.
    private var fieldOwner: UUID?

    /// A nil field withdraws only this owner's own.
    func publishField(_ field: FieldUnderTabBar?, from owner: UUID) {
        guard let field else { return withdrawField(from: owner) }
        fieldUnderTabBar = field
        fieldOwner = owner
    }

    /// Does nothing if another view has published since. The Feed tab's field view shares this
    /// store and can disappear after the chart reappears.
    func withdrawField(from owner: UUID) {
        if fieldOwner == owner { clearField() }
    }

    /// For a page with no field.
    func clearField() {
        fieldUnderTabBar = nil
        fieldOwner = nil
    }

    /// The look of the team whose uniforms are open in the archive, which may not be the
    /// current team; nil on the archive's root. RootTabView matches the tab bar's backing to it.
    var openedUniformsLook: TeamLook?

    /// The depth-chart edit bar, while edit mode is on.
    /// Same publish-up shape as `colors` — TeamDetailView owns edit mode, but the bar has to
    /// be drawn by RootTabView, over the tab bar, because hiding the tab bar from inside the
    /// tab re-lays-out the whole page on a UIKit animation (the edit-mode "bounce").
    private(set) var editBar: DepthChartEditBarRequest?

    func showEditBar(_ request: DepthChartEditBarRequest?) {
        editBar = request
    }
}

/// The painted field and the height it is laid out in, which ends at the top of the tab bar.
struct FieldUnderTabBar: Equatable {
    let markings: FieldMarkings
    let height: CGFloat
}

/// What RootTabView needs to draw the depth-chart edit bar over the tab bar.
struct DepthChartEditBarRequest {
    /// The tab bar's footprint (the tab content's bottom safe-area inset), measured by
    /// TeamDetailView — the region the bar and its backing cover.
    let tabBarInset: CGFloat
    let isMotionReduced: Bool
    var onReset: (@MainActor () -> Void)?
    let onDone: @MainActor () -> Void
}
