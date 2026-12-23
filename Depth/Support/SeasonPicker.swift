import SwiftUI

// Shared season picker — trigger button + sheet — for Schedule and Stats, replacing the
// old inline SeasonChipRow (a flat horizontally-scrolling list of chips that stopped
// scaling once team_stats ingest landed seasons back to 1999, ~25+ entries). The sheet
// is the same List shape as History's HistorySeasonSheet, generalized to a plain Int
// season instead of HistorySeason's current/past distinction — Schedule and Stats have
// no roster-vs-historical wrinkle to encode. Originally duplicated per-screen
// unified into one component after that duplication carried a bug into both
// copies (a raw `Text("\(season) SEASON")` interpolation is a SwiftUI
// `LocalizedStringKey` literal, which formats an interpolated `Int` with locale
// grouping — "2,026" instead of "2026" — `Text(verbatim:)` here avoids it once, for
// both screens).
//
// The "Back to current" action belongs next to the trigger that opened the sheet, in the
// same row, so it stays reachable without opening the sheet. `SeasonPickerTrigger` renders
// that affordance; the sheet does not need a second copy.
//
// Styled as a Liquid Glass control (`.buttonStyle(.glass)`, iOS 26+) — a clear/outlined
// button, matching the rest of the OS's current material language — with a plain
// bordered fallback pre-26 rather than gating the whole trigger behind availability.
struct SeasonPickerTrigger: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.teamLook) private var look
    let season: Int?
    let identifier: String
    /// True while a non-current season is selected — shows the "back to current"
    /// button beside the trigger.
    let isHistorical: Bool
    /// A line at the trailing edge, such as the team's record. Uniform look only.
    var detail: Detail?
    let onBackToCurrent: () -> Void
    let action: () -> Void

    struct Detail {
        let text: String
        var accessibilityLabel: String?
        let identifier: String
    }

    var body: some View {
        if look == nil { classicBody } else { uniformBody }
    }

    /// The season as a plain heading set straight on the header, with `detail` opposite.
    private var uniformBody: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.xs))
        return layout {
            HStack(spacing: DesignTokens.Spacing.xs) {
                Button(action: action) {
                    HStack(spacing: DesignTokens.Spacing.xs) {
                        Text(verbatim: season.map { "\($0) season" } ?? "Season")
                        Image(systemName: "chevron.down").font(.caption.weight(.bold))
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier(identifier)
                if isHistorical {
                    Button(action: onBackToCurrent) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.caption.weight(.bold))
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Back to current season")
                    .accessibilityIdentifier("\(identifier)-back-to-current")
                }
            }
            .buttonStyle(.plain)
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
            if let detail {
                Text(verbatim: detail.text)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.8)
                    .accessibilityLabel(detail.accessibilityLabel ?? detail.text)
                    .accessibilityIdentifier(detail.identifier)
            }
        }
        .font(.subheadline.weight(.heavy))
        .foregroundStyle(DesignTokens.Colors.textPrimary)
    }

    private var classicBody: some View {
        // `Spacer()` only appears when the back-to-current button does, so a single
        // trigger still just hugs its own content (leading) instead of centering.
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.xs))
        return layout {
            Button(action: action) {
                HStack(spacing: 4) {
                    // White stays legible against every team when the translucent material
                    // reduces contrast with the team's accent color.
                    Text(verbatim: season.map { "\($0) SEASON" } ?? "SEASON")
                        .font(.caption.bold())
                        .tracking(0.1)
                    Image(systemName: "chevron.down")
                        .font(.caption2.bold())
                }
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .padding(.horizontal, DesignTokens.Spacing.sm)
            }
            .frame(minHeight: 44)
            .modifier(GlassTriggerStyle())
            .accessibilityIdentifier(identifier)

            if isHistorical {
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }

                // A text label keeps the action discoverable, and spacing it to the row's
                // far edge makes it a distinct control. Its capsule matches the trigger.
                Button(action: onBackToCurrent) {
                    HStack(spacing: 4) {
                        Text("Back to current season")
                            .font(.caption.bold())
                        Image(systemName: "arrow.uturn.backward")
                            .font(.caption2.bold())
                    }
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .padding(.horizontal, DesignTokens.Spacing.sm)
                }
                .frame(minHeight: 44)
                .modifier(GlassTriggerStyle())
                .accessibilityIdentifier("\(identifier)-back-to-current")
            }
        }
    }
}

/// Liquid Glass on iOS 26+ (the system's own clear/outlined material); a bordered
/// capsule standing in for it pre-26, since `.glass` itself isn't available there.
private struct GlassTriggerStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.buttonStyle(.glass)
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(DesignTokens.Colors.borderInput, lineWidth: 1))
        }
    }
}

struct SeasonPickerItem: Identifiable {
    let season: Int
    var isUpcoming: Bool = false

    var id: Int { season }
}

struct SeasonPickerSheet: View {
    @Environment(\.depthChrome) private var chrome
    /// Newest season first, matching both callers' natural query/stride order.
    let items: [SeasonPickerItem]
    let selectedSeason: Int
    let accent: Color
    let identifierPrefix: String
    let onSelect: (Int) -> Void
    /// The season tapped in this sheet, so a pick ticks before the caller dismisses it.
    /// Re-tapping the selected season changes nothing and stays silent.
    @State private var pickedSeason: Int?

    var body: some View {
        DepthSheet(
            title: "Seasons",
            showDragIndicator: true,
            closeIdentifier: "\(identifierPrefix)-season-close"
        ) {
            List(Array(items.enumerated()), id: \.element.id) { index, item in
                Button {
                    if item.season != selectedSeason { pickedSeason = item.season }
                    onSelect(item.season)
                } label: {
                    HStack {
                        Text(String(item.season))
                        if item.isUpcoming {
                            Text("UPCOMING")
                                .font(.caption2.bold())
                                .tracking(0.4)
                                .foregroundStyle(chrome.mark(classic: accent))
                        }
                        Spacer()
                        if item.season == selectedSeason {
                            Image(systemName: "checkmark")
                                .foregroundStyle(chrome.mark(classic: accent))
                                .accessibilityLabel("Selected")
                        }
                    }
                    // The full row, including the trailing spacer, must register taps.
                    .contentShape(Rectangle())
                }
                .frame(minHeight: 44)
                .accessibilityIdentifier("\(identifierPrefix)-season-\(item.season)")
                // A String, not a literal: a `LocalizedStringKey` would group the Int
                // ("2,026"), the same trap as the trigger's `Text(verbatim:)` above.
                .accessibilityLabel(
                    String(item.season) + (item.season == selectedSeason ? ", selected" : "")
                )
                // Rounded top corners on the first row and bottom corners on the last —
                // interior rows stay square so they read as one continuous card, not a
                // stack of separately-rounded pills. Softens the flat edges that used to
                // butt straight into the sheet's own top/bottom padding.
                .listRowBackground(
                    UnevenRoundedRectangle(
                        topLeadingRadius: index == 0 ? DesignTokens.Radius.sm : 0,
                        bottomLeadingRadius: index == items.count - 1 ? DesignTokens.Radius.sm : 0,
                        bottomTrailingRadius: index == items.count - 1 ? DesignTokens.Radius.sm : 0,
                        topTrailingRadius: index == 0 ? DesignTokens.Radius.sm : 0
                    )
                    .fill(DesignTokens.Colors.surfaceCard2)
                )
                // Plain-style List draws a separator above the first row and below the
                // last by default (unlike a Section's interior rows) — hide those two
                // edges so the row's own surfaceCard2 background reads as the divider,
                // matching TeamListView's TeamSearchRowPresentation treatment.
                .listRowSeparator(index == 0 ? .hidden : .visible, edges: .top)
                .listRowSeparator(
                    TeamSearchRowPresentation.showsSeparator(after: index, count: items.count)
                        ? .visible : .hidden,
                    edges: .bottom
                )
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            // A plain List reserves its own top/bottom content margin by default — with
            // no row background there, it read as a flat strip of the sheet's plain `bg`
            // wedged between the nav bar and the first card. Zeroing it lets the rounded
            // first/last row sit flush against the chrome instead.
            .contentMargins(.top, 0, for: .scrollContent)
            .contentMargins(.bottom, 0, for: .scrollContent)
            // No "Back to current" here — that escape hatch now lives on
            // `SeasonPickerTrigger`, beside the button that opens this sheet
            // Tapping the current row provides the same escape hatch. The X in the corner
            // comes from `DepthSheet`.
        }
        .sensoryFeedback(.selection, trigger: pickedSeason)
    }
}
