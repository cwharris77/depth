import SwiftUI

// Edit-mode reorder surface for one position (2026-09-11 merge spec). With the player card
// gone, "Edit Depth Chart" routes a field tap here instead of to the player profile: the
// position's drag list (DepthReorderList — long-press pickup, haptics, VoiceOver Move
// Up/Down), the CUSTOM tag, and Reset. Writes go through the caller's callbacks, which
// TeamDetailView wires to the same local-first override writer used by the depth chart.
//
// `players` is a presentation-time value: the sheet content closure doesn't re-run after a
// commit, so the rendered order and CUSTOM state are local @State seeded from it.
struct PositionReorderSheet: View {
    @Environment(\.depthChrome) private var chrome
    let position: Position
    /// The tapped dot's row keeps the team-accent highlight, so the user can see which
    /// player they opened the sheet from.
    let highlightedPlayerID: String
    let accent: Color
    /// The position's pre-override order, which Reset restores.
    let defaultOrder: [Player]
    let onReorder: ([String]) -> Void
    let onReset: () -> Void

    @State private var players: [Player]
    @State private var isCustom: Bool

    init(
        position: Position,
        players: [Player],
        defaultOrder: [Player],
        isCustom: Bool,
        highlightedPlayerID: String,
        accent: Color,
        onReorder: @escaping ([String]) -> Void,
        onReset: @escaping () -> Void
    ) {
        self.position = position
        self.highlightedPlayerID = highlightedPlayerID
        self.accent = accent
        self.defaultOrder = defaultOrder
        self.onReorder = onReorder
        self.onReset = onReset
        _players = State(initialValue: players)
        _isCustom = State(initialValue: isCustom)
    }

    var body: some View {
        // `.medium` resolves to `[.medium, .large]`, so the sheet can always be dragged up
        // — but it *opens* at the first detent, and DepthReorderList's long-press drag does
        // not autoscroll. A deep room (the WR/CB run of 8-10) shows ~4 rows at `.medium`,
        // turning a rank-9-to-rank-1 move into repeated scroll/drag cycles; those rooms open
        // full height, where the whole list is already on screen. Shallow rooms (QB, K, P)
        // keep the compact detent rather than a wall of empty space.
        DepthSheet(title: position.fullName, sizing: players.count > 5 ? .full : .medium) {
            // A ScrollView, not a List: DepthReorderList's long-press-then-drag gesture is
            // the disambiguator against this scroll (see its header), and a List would add
            // its own competing reorder and scroll behavior.
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                    // The row's height is reserved unconditionally: the
                    // CUSTOM tag and Reset appear the moment a drag commits, and gating the
                    // whole row on `isCustom` pushed the list you were just dragging in
                    // down by its height mid-interaction. `Color.clear` at the Reset
                    // button's 44pt hit target holds the lane open so nothing moves.
                    // Still conditional *content*, not opacity — the reorder tests assert
                    // the tag and Reset are absent from the accessibility tree when the
                    // position is not custom.
                    ZStack(alignment: .leading) {
                        Color.clear.frame(height: 44)
                        if isCustom {
                            HStack(spacing: DesignTokens.Spacing.sm) {
                                customTag
                                Spacer()
                                resetButton
                            }
                        }
                    }
                    DepthReorderList(
                        players: $players,
                        currentPlayerID: highlightedPlayerID,
                        accent: chrome.mark(classic: accent),
                        onCommit: commit
                    )
                    .depthCard(dense: true, padded: false)
                }
                .padding()
            }
            .scrollIndicators(.hidden)
            // The tag/Reset/row identifiers are the card's (player-profile-depth-*) on
            // purpose: the reorder UI tests changed how they reach this list, not what they
            // assert about it.
            .accessibilityIdentifier("position-reorder-sheet")
        }
    }

    // Web parity (Badge variant="tag"): accent text on a 10%-alpha accent fill with an
    // accent-tinted border. The 6/2 inset is deliberately off the DesignTokens.Spacing
    // 8-point scale — it is the Badge pill's own metric, carried verbatim from the deleted
    // player card, and `xs`/`sm` (4/8) visibly over- or under-inflate a caption-sized
    // capsule. Pill-specific, not a missing token.
    private var customTag: some View {
        let accent = chrome.mark(classic: accent)
        return Text("CUSTOM")
            .font(.caption.bold())
            .foregroundStyle(accent)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(accent.opacity(0.10)))
            .overlay {
                Capsule().strokeBorder(accent.opacity(0.33), lineWidth: 1)
            }
            .accessibilityIdentifier("player-profile-depth-custom")
    }

    private var resetButton: some View {
        Button(action: reset) {
            HStack(spacing: 4) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.caption2.weight(.bold))
                Text("Reset")
                    .font(.caption.bold())
            }
            .foregroundStyle(chrome.mutedText)
            .padding(.horizontal, DesignTokens.Spacing.sm)
            .padding(.vertical, DesignTokens.Spacing.xs)
            // A 44pt hit target without inflating the pill's visual size; the shape sits
            // on the label after its frame:
            // the shape sits on the label, after its frame.
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("player-profile-depth-reset")
    }

    private func commit(_ ordered: [Player]) {
        let reranked = rerankedPlayers(ordered)
        let orderedIDs = reranked.map(\.id)
        // Returning a starter to their original slot restores the default depth
        // chart. This sheet owns the visible CUSTOM flag, so it must make the same decision
        // as its persistence callback instead of marking every completed drag as custom.
        if orderedIDs == defaultOrder.map(\.id) {
            onReset()
            players = defaultOrder
            isCustom = false
        } else {
            onReorder(orderedIDs)
            players = reranked
            isCustom = true
        }
    }

    private func reset() {
        onReset()
        players = defaultOrder
        isCustom = false
    }
}
