import SwiftUI

/// The colors a screen paints its chrome with: the current team's when the uniform look is on,
/// the app's own tokens otherwise. Screens read it from the environment (`\.depthChrome`)
/// instead of branching on the look for every color.
struct DepthChrome {
    /// Nil with the uniform look off.
    let look: TeamLook?

    /// The ground of a page or a sheet.
    var ground: Color { color(\.page, DesignTokens.Colors.bg) }
    /// A bounded panel on `ground`.
    var card: Color { color(\.card, DesignTokens.Colors.surfaceCard) }
    /// The selected item and the primary button. Text on it is `onFill`.
    var fill: Color { color(\.bright, DesignTokens.Colors.accent) }
    var onFill: Color { color(\.onBright, DesignTokens.Colors.onAccent) }
    /// Links, checkmarks and outlines drawn straight on `ground` or `card`.
    var mark: Color { mark(classic: DesignTokens.Colors.accent) }
    /// The on state of a switch, whose knob is always white.
    var switchOn: Color { color(\.switchOn, DesignTokens.Colors.switchOn) }

    /// Secondary labels. The uniform look has one gray, lightened until it reads on every
    /// ground of the team, header texture included.
    var mutedText: Color { color(\.mutedText, DesignTokens.Colors.textMuted) }
    var faintText: Color { color(\.mutedText, DesignTokens.Colors.textFaint) }
    var faintestText: Color { color(\.mutedText, DesignTokens.Colors.textFaintest) }

    /// Secondary labels set straight on team art, which can be lighter than any plain ground.
    var artMutedText: Color { color(\.artMutedText, DesignTokens.Colors.textMuted) }
    var artFaintText: Color { color(\.artMutedText, DesignTokens.Colors.textFaint) }
    /// Secondary figures in a table on `insetFill`.
    var insetMutedText: Color {
        look == nil ? DesignTokens.Colors.textMuted : Color(hex: TeamLook.insetMutedText)
    }
    /// Notes the classic look draws in the system's secondary gray, on the header or its art.
    var systemSecondaryText: AnyShapeStyle {
        look == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(artMutedText)
    }

    /// Errors, destructive actions and losses as text on a page, card or inset table.
    var danger: Color { status("#FF6B6B", DesignTokens.Colors.danger) }
    var injured: Color { status("#EF5350", DesignTokens.Colors.statusInjured) }
    /// A win or a loss as text over team art.
    var artWin: Color { artStatus("#30D158", DesignTokens.Colors.statusWin) }
    var artInjured: Color { artStatus("#EF5350", DesignTokens.Colors.statusInjured) }
    /// `danger` on the header's lit ground.
    var headerDanger: Color {
        look.map { Color(hex: $0.headerText("#FF6B6B")) } ?? DesignTokens.Colors.danger
    }

    /// A table laid over the page, dark enough that its rows read over any team's art.
    static let insetFill = DesignTokens.Colors.bg.opacity(TeamLook.insetOpacity)
    static let insetStripe = Color.white.opacity(TeamLook.stripeOpacity)

    /// A quiet control. It darkens what is under it, where a white tint would lift the ground
    /// toward the color of its white label; the border keeps its shape on a near-black team.
    static let quietFill = Color.black.opacity(0.28)
    static let quietBorder = Color.white.opacity(0.35)

    /// A selected filter chip: a solid fill in the uniform look, an accent wash otherwise.
    var chipFill: Color { color(\.bright, DesignTokens.Colors.accent.opacity(0.16)) }
    var chipText: Color { color(\.onBright, DesignTokens.Colors.accentSoft) }
    var chipBorder: Color {
        look == nil ? DesignTokens.Colors.accent.opacity(0.66) : .clear
    }

    /// A `List` or `Form` row's fill; nil keeps the system's.
    var listRow: Color? { look.map { Color(hex: $0.card) } }

    /// `mark`, for a view that is handed its own accent for the classic look.
    func mark(classic: Color) -> Color { color(\.brightMark, classic) }

    private func status(_ hex: String, _ classic: Color) -> Color {
        look.map { Color(hex: $0.statusText(hex)) } ?? classic
    }

    private func artStatus(_ hex: String, _ classic: Color) -> Color {
        look.map { Color(hex: $0.artText(hex)) } ?? classic
    }

    private func color(_ key: KeyPath<TeamLook, String>, _ classic: Color) -> Color {
        look.map { Color(hex: $0[keyPath: key]) } ?? classic
    }
}

extension EnvironmentValues {
    /// The app-wide store the tab bar's backing is read from. A past team's page keeps a store
    /// of its own, so this one travels in the environment.
    @Entry var tabBarStore: CurrentTeamStore?
    /// Whether the system bars are vertical. Read once by the root, so the root and the pages
    /// can't disagree while a foldable is moving.
    @Entry var hasVerticalBar = false

    var depthChrome: DepthChrome { DepthChrome(look: teamLook) }
}

extension TeamLook {
    /// The look for a team other than the current one, or nil with `uniformLook` off.
    @MainActor
    static func ifEnabled(colors: JerseyColors?, teamId: String?) -> TeamLook? {
        guard DepthEnvironment.featureFlags.isEnabled(.uniformLook), let colors else { return nil }
        return TeamLook(colors: colors, teamId: teamId)
    }

    /// The look for a page about several teams or none, or nil with `uniformLook` off.
    @MainActor
    static var neutralIfEnabled: TeamLook? {
        DepthEnvironment.featureFlags.isEnabled(.uniformLook) ? .neutral : nil
    }
}

private struct NeutralChromeModifier: ViewModifier {
    func body(content: Content) -> some View {
        if let look = TeamLook.neutralIfEnabled {
            content.environment(\.teamLook, look).tint(Color(hex: look.brightMark))
        } else {
            content
        }
    }
}

private struct GroundModifier: ViewModifier {
    @Environment(\.teamLook) private var look
    let isTextured: Bool
    let art: ArtSurface?

    func body(content: Content) -> some View {
        content.background {
            Group {
                if let look, isTextured {
                    UniformTextureView(look: look, art: art)
                } else {
                    DepthChrome(look: look).ground
                }
            }
            .ignoresSafeArea()
        }
    }
}

private struct GroundPublisher: ViewModifier {
    @Environment(\.teamLook) private var look
    @Environment(\.tabBarStore) private var store
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                isVisible = true
                store?.visiblePageLook = look
                store?.fieldUnderTabBar = nil
            }
            .onDisappear { isVisible = false }
            // A past team's colors load after its page appears.
            .onChange(of: look) { _, look in
                if isVisible { store?.visiblePageLook = look }
            }
    }
}

private struct StateButtonModifier: ViewModifier {
    @Environment(\.teamLook) private var look

    func body(content: Content) -> some View {
        if look != nil {
            content.depthProminentButton().frame(maxWidth: 240)
        } else {
            content
        }
    }
}

private struct SecondaryButtonModifier: ViewModifier {
    @Environment(\.teamLook) private var look

    func body(content: Content) -> some View {
        if look != nil {
            content.buttonStyle(.depth(.secondary))
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

private struct ListGroundModifier: ViewModifier {
    @Environment(\.teamLook) private var look

    func body(content: Content) -> some View {
        content.scrollContentBackground(look == nil ? .automatic : .hidden)
    }
}

extension View {
    /// A page wears a team's colors only when it is about that team. This is for the others,
    /// which would otherwise take on the Field tab's team.
    func neutralChrome() -> some View {
        modifier(NeutralChromeModifier())
    }

    /// The screen's ground, out to every edge. `textured` lights the top of it in the uniform look,
    /// with the team's `art` in that light when a surface is named. Text there must be white or
    /// `DepthChrome.mutedText`.
    func depthGround(textured: Bool = false, art: ArtSurface? = nil) -> some View {
        modifier(GroundModifier(isTextured: textured, art: art))
    }

    /// Matches the tab bar's backing to this page while it is on screen. For pages in the Depth
    /// Charts tab's stack; put it inside any `teamLook` override.
    func publishesGround() -> some View {
        modifier(GroundPublisher())
    }

    /// The action under an empty or error message: the flat team button in the uniform look,
    /// unstyled otherwise.
    func depthStateButton() -> some View {
        modifier(StateButtonModifier())
    }

    /// The capsule behind a small white-labeled control on the header or a team's art.
    func depthQuietCapsule() -> some View {
        background(DepthChrome.quietFill, in: Capsule())
            .overlay { Capsule().strokeBorder(DepthChrome.quietBorder, lineWidth: 1) }
    }

    /// `.bordered`, or the uniform look's flat neutral button when it is on.
    func depthSecondaryButton() -> some View {
        modifier(SecondaryButtonModifier())
    }

    /// Lets the sheet's ground show behind a system-styled `List` or `Form` in the uniform
    /// look. Pair with `DepthChrome.listRow` on the rows.
    func depthListGround() -> some View {
        modifier(ListGroundModifier())
    }
}
