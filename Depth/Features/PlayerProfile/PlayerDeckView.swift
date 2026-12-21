import SwiftUI

/// The player's cards, one per stay with a team, swiped sideways. Swiping only moves between
/// cards; tapping a card flips it, and its team strip opens that team's page.
struct PlayerDeckView: View {
    let cards: [PlayerCardModel]
    let player: Player
    let careerStats: [PlayerSeasonStats]
    let onOpenTeam: (PlayerCardModel) -> Void

    init(
        cards: [PlayerCardModel], player: Player, careerStats: [PlayerSeasonStats],
        startIndex: Int = 0, onOpenTeam: @escaping (PlayerCardModel) -> Void
    ) {
        self.cards = cards
        self.player = player
        self.careerStats = careerStats
        self.onOpenTeam = onOpenTeam
        _index = State(initialValue: min(max(startIndex, 0), max(cards.count - 1, 0)))
    }

    @Environment(\.dismiss) private var dismiss
    @State private var index: Int
    /// Which cards are showing their back. Cleared when the page changes, so every card a
    /// swipe lands on shows its front.
    @State private var flipped: Set<String> = []

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            HStack {
                Text("\(cards.count) teams")
                    .font(.headline)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Done") { dismiss() }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("player-deck-done")
            }
            .padding(.horizontal, DesignTokens.Spacing.screenMargin)

            TabView(selection: $index) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { offset, card in
                    PlayerTradingCard(
                        card: card, player: player, careerStats: careerStats,
                        isFlipped: flippedBinding(card),
                        stackedBehind: offset < cards.count - 1 ? 1 : 0,
                        onOpenTeam: { open in
                            dismiss()
                            onOpenTeam(open)
                        }
                    )
                    .padding(.horizontal, DesignTokens.Spacing.xl)
                    .tag(offset)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Card \(offset + 1) of \(cards.count)")
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .onChange(of: index) { _, _ in flipped = [] }

            HStack(spacing: DesignTokens.Spacing.sm) {
                ForEach(cards.indices, id: \.self) { offset in
                    Circle()
                        .fill(
                            offset == index
                                ? DesignTokens.Colors.textPrimary
                                : DesignTokens.Colors.textFaintest
                        )
                        .frame(width: 7, height: 7)
                }
            }
            .accessibilityHidden(true)
            .padding(.bottom, DesignTokens.Spacing.md)
        }
        .background(DesignTokens.Colors.bg)
        .accessibilityIdentifier("player-deck")
    }

    private func flippedBinding(_ card: PlayerCardModel) -> Binding<Bool> {
        Binding(
            get: { flipped.contains(card.id) },
            set: { isFlipped in
                if isFlipped { flipped.insert(card.id) } else { flipped.remove(card.id) }
            })
    }
}
