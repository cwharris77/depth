import SwiftUI

// The app's universal top nav, shared by
// every top-level screen (team page, Compare, Uniforms) instead of each screen
// hand-rolling its own `ToolbarItem`s. This is what closed the actual bug behind this
// tab-bar/account placement and the app-wide brand mark were
// independently editing near-duplicate toolbar code in TeamDetailView/CompareView/
// UniformsTab/SettingsView and drifting out of sync. One shared definition here means
// there's only one place to get the brand mark, the team-pill/account spacing, and the
// account button right — every screen inherits it instead of re-implementing it.
//
// Built on the system `.toolbar` API, not a custom nav bar — deliberately. It keeps
// native nav-bar behavior (large-title collapse, back-button integration, accessibility,
// Liquid Glass theming) for free. The one thing it gives up is exact control over the
// system's own trailing-edge inset (there's no public API to read or override it,
// hence `toolbarTrailingSystemInset` below being an empirically-measured constant
// rather than a real token) — an accepted tradeoff, not a bug to keep chasing.
//
// `showTeamPicker`'s conditional rendering is the "team pill only exists on the roster
// page" requirement: pass a team pill on the team page, `EmptyView()` everywhere else.
@MainActor
@ToolbarContentBuilder
func depthTopNavToolbar<TeamPill: View>(
    @ViewBuilder teamPill: @escaping () -> TeamPill,
    onFeedTap: (() -> Void)? = nil,
    feedHasUnread: Bool = false,
    onSearchTap: (() -> Void)? = nil,
    onBackToField: (() -> Void)? = nil,
    backTitle: String = "Field",
    onAccountTap: @escaping () -> Void
) -> some ToolbarContent {
    if #available(iOS 26.0, *) {
        // Both items need `.sharedBackgroundVisibility(.hidden)` on 26+, not just the
        // trailing group — the leading brand mark was missing it, so Liquid Glass left
        // its own default circular backdrop showing behind the mark (a visible ring the
        // mark's own drawing never accounted for).
        ToolbarItem(placement: .topBarLeading) {
            DepthTopNavLeading(onBackToField: onBackToField, backTitle: backTitle)
        }
        .sharedBackgroundVisibility(.hidden)
        ToolbarItem(placement: .topBarTrailing) {
            DepthTopNavTrailingGroup(
                teamPill: teamPill, onFeedTap: onFeedTap, feedHasUnread: feedHasUnread,
                onSearchTap: onSearchTap, onAccountTap: onAccountTap)
        }
        .sharedBackgroundVisibility(.hidden)
    } else {
        ToolbarItem(placement: .topBarLeading) {
            DepthTopNavLeading(onBackToField: onBackToField, backTitle: backTitle)
        }
        ToolbarItem(placement: .topBarTrailing) {
            DepthTopNavTrailingGroup(
                teamPill: teamPill, onFeedTap: onFeedTap, feedHasUnread: feedHasUnread,
                onSearchTap: onSearchTap, onAccountTap: onAccountTap)
        }
    }
}

/// The brand mark, or the way back to the field from a team's other pages.
@MainActor
private struct DepthTopNavLeading: View {
    let onBackToField: (() -> Void)?
    let backTitle: String

    var body: some View {
        if let onBackToField {
            Button(action: onBackToField) {
                HStack(spacing: DesignTokens.Spacing.xs) {
                    Image(systemName: "chevron.left").font(.body.weight(.semibold))
                    Text(backTitle).font(.headline)
                }
                .foregroundStyle(.white)
                .fixedSize()
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to \(backTitle == "Field" ? "field" : backTitle)")
            .accessibilityIdentifier("back-to-\(backTitle.lowercased())")
        } else {
            DepthBrandMark(size: 36)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The trailing half of `depthTopNavToolbar`: an optional team pill plus the account
/// button, laid out as one `HStack` (not two separate `ToolbarItem`s) so their gap is
/// our own explicit `Spacing.xs` rather than the system's fixed inter-item spacing.
@MainActor
private struct DepthTopNavTrailingGroup<TeamPill: View>: View {
    @ViewBuilder let teamPill: () -> TeamPill
    let onFeedTap: (() -> Void)?
    let feedHasUnread: Bool
    let onSearchTap: (() -> Void)?
    let onAccountTap: () -> Void

    /// Empirically measured gap iOS reserves after trailing toolbar content before the
    /// true safe-area edge (not a design token — a workaround for the lack of a public
    /// API to read or override it).
    /// worth further hand-tuning against an unreadable system constant.
    private static var toolbarTrailingSystemInset: CGFloat { 32 }

    var body: some View {
        if #available(iOS 27.1, *) {
            VerticalBarReader { group(inVerticalBar: $0) }
        } else {
            group(inVerticalBar: false)
        }
    }

    /// In a vertical system bar the item is centered in a column narrower than the
    /// horizontal group, so the controls stack and the trailing-inset correction (which
    /// only applies to a horizontal bar) is dropped.
    private func group(inVerticalBar: Bool) -> some View {
        let layout =
            inVerticalBar
            ? AnyLayout(VStackLayout(spacing: DesignTokens.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.xs))
        return layout {
            teamPill()
            if let onFeedTap {
                Button(action: onFeedTap) {
                    Image(systemName: "bell")
                        .overlay(alignment: .topTrailing) {
                            if feedHasUnread {
                                Circle().fill(DesignTokens.Colors.accent)
                                    .frame(width: 8, height: 8)
                                    .offset(x: 3, y: -2)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("What's new")
                .accessibilityValue(feedHasUnread ? "New" : "")
                .accessibilityIdentifier("team-feed-button")
            }
            // Next to the account button so it stays put on screens without a team pill.
            if let onSearchTap {
                Button(action: onSearchTap) {
                    Image(systemName: "magnifyingglass")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Search")
                .accessibilityIdentifier("header-search")
            }
            Button(action: onAccountTap) {
                Image(systemName: "person.crop.circle")
                    .frame(
                        minWidth: 44, minHeight: 44,
                        alignment: inVerticalBar ? .center : .leading
                    )
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Account")
            .accessibilityIdentifier("account-button")
        }
        // The bar lays a button out at its own height, shorter than 44 points, and
        // only passes on touches inside this group's frame. Without a team pill to
        // stretch the group, touches in the top and bottom of each button's 44-point
        // target would be dropped.
        .frame(minHeight: 44)
        .padding(
            .trailing,
            inVerticalBar
                ? 0 : DesignTokens.Spacing.screenMargin - Self.toolbarTrailingSystemInset)
    }
}

extension View {
    /// Keeps `hasVerticalBar` current with whether the system bars, tab bar included, are
    /// vertical. That changes while the app runs, as a foldable is opened or closed.
    func readsVerticalBar(_ hasVerticalBar: Binding<Bool>) -> some View {
        background {
            if #available(iOS 27.1, *) {
                VerticalBarReader { isVertical in
                    Color.clear.onChange(of: isVertical, initial: true) {
                        hasVerticalBar.wrappedValue = isVertical
                    }
                }
            }
        }
    }
}

/// Reports whether the toolbar sits in a vertical system bar, which the system places on
/// a leading or trailing edge in some device configurations.
/// `toolbarVerticalEdge` ships in the iOS 27.1 SDK (Swift 6.4 toolchains); older SDKs
/// cannot place bars vertically, so they always report `false`.
@available(iOS 27.1, *)
struct VerticalBarReader<Content: View>: View {
    #if compiler(>=6.4)
        @Environment(\.toolbarVerticalEdge) private var verticalEdge
    #endif
    @ViewBuilder let content: (Bool) -> Content

    var body: some View {
        #if compiler(>=6.4)
            content(verticalEdge != nil)
        #else
            content(false)
        #endif
    }
}
