import SwiftUI

/// The player's cards, one for each stay with a team. The newest sits on top with the older
/// ones fanned out behind its trailing edge; swiping deals through them, and a row of teams
/// and years jumps to one. A tab under the card turns it over.
struct PlayerDeckView: View {
    let cards: [PlayerCardModel]
    let player: Player
    let careerStats: [PlayerSeasonStats]
    /// The width of the page the deck spans.
    let pageWidth: CGFloat
    let onOpenTeam: (PlayerCardModel) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The card on top, by id. Nil until something moves the deck, which is the first card.
    @State private var topID: String?
    /// The card showing its back. A swipe turns every card to its front again.
    @State private var flippedID: String?

    private static let fanStep: CGFloat = 12
    /// How many older cards show behind the top one.
    private static let fanDepth: CGFloat = 4

    private var cardWidth: CGFloat { min(pageWidth - 72, 380) }
    private var leading: CGFloat {
        cards.count > 1
            ? max(
                DesignTokens.Spacing.screenMargin,
                (pageWidth - cardWidth - Self.fanStep * Self.fanDepth) / 2)
            : (pageWidth - cardWidth) / 2
    }
    private var topIndex: Int { cards.firstIndex { $0.id == topID } ?? 0 }

    var body: some View {
        if cards.indices.contains(topIndex) {
            let top = cards[topIndex]
            VStack(alignment: .leading, spacing: 0) {
                deck
                    // Above the tab, which slides out from under the card.
                    .zIndex(1)
                turnTab(top)
                    .frame(width: cardWidth)
                    .padding(.leading, leading)
                if cards.count > 1 {
                    teamRow(top)
                        .padding(.top, DesignTokens.Spacing.md)
                }
                if !top.isCurrent, top.team != nil, top.stint != nil {
                    teamLink(top)
                        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                }
            }
            .frame(width: pageWidth, alignment: .leading)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("player-deck")
        }
    }

    // MARK: - Cards

    @ViewBuilder
    private var deck: some View {
        if cards.count > 1 {
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                        page(card, index: index)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $topID)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .frame(height: cardWidth * PlayerTradingCard.aspect)
            .onChange(of: topID) { _, _ in flippedID = nil }
        } else if let card = cards.first {
            cardView(card)
                .padding(.leading, leading)
        }
    }

    /// Every card has a page of the scroll view to itself. A page still to come is pulled back
    /// under the top card and set one step along the fan, so scrolling deals the top card off
    /// and moves the rest up.
    private func page(_ card: PlayerCardModel, index: Int) -> some View {
        let isTop = index == topIndex
        let (width, step, depth) = (pageWidth, Self.fanStep, Self.fanDepth)
        let turn: Double = reduceMotion ? 0 : 9
        return cardView(card)
            .visualEffect { content, proxy in
                let x = proxy.frame(in: .scrollView(axis: .horizontal)).minX - leadingInset
                let position = x / width
                let behind = max(position, 0)
                return
                    content
                    .scaleEffect(1 - min(behind, depth) * 0.035, anchor: .trailing)
                    .rotationEffect(.degrees(min(position, 0) * turn), anchor: .bottom)
                    .offset(x: position > 0 ? min(behind, depth) * step - x : 0)
                    .opacity(behind > depth + 0.5 ? 0 : 1)
            }
            .padding(.leading, leading)
            .frame(width: width, alignment: .leading)
            .zIndex(Double(cards.count - index))
            // The slivers behind the top card are not controls of their own.
            .allowsHitTesting(isTop)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Card \(index + 1) of \(cards.count)")
            .accessibilityHidden(!isTop)
    }

    private var leadingInset: CGFloat { leading }

    private func cardView(_ card: PlayerCardModel) -> some View {
        PlayerTradingCard(
            card: card, player: player, careerStats: careerStats, width: cardWidth,
            isFlipped: Binding(
                get: { flippedID == card.id }, set: { flippedID = $0 ? card.id : nil }))
    }

    // MARK: - Controls

    private func turnTab(_ card: PlayerCardModel) -> some View {
        let isBack = flippedID == card.id
        return Button {
            flippedID = isBack ? nil : card.id
        } label: {
            Text(
                isBack
                    ? "Front of card" : card.isCurrent ? "Career stats" : "\(card.teamName) stats"
            )
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(CardStock.ink)
            .padding(.horizontal, DesignTokens.Spacing.lg)
            .frame(minWidth: 180, minHeight: 44)
            .background {
                UnevenRoundedRectangle(
                    bottomLeadingRadius: DesignTokens.Radius.md,
                    bottomTrailingRadius: DesignTokens.Radius.md
                )
                .fill(CardStock.tab)
                // Runs up behind the card, whose rounded corners would show the page.
                .padding(.top, -DesignTokens.Spacing.sm)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Turns the card over")
        .accessibilityIdentifier("player-card-turn")
    }

    /// Each team and its years. The chips share the width while they fit and scroll when they
    /// don't.
    private func teamRow(_ top: PlayerCardModel) -> some View {
        ViewThatFits(in: .horizontal) {
            chips(top, fills: true)
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            ScrollView(.horizontal, showsIndicators: false) {
                chips(top, fills: false)
                    .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            }
        }
        .frame(width: pageWidth)
    }

    private func chips(_ top: PlayerCardModel, fills: Bool) -> some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            ForEach(cards) { card in
                let isTop = card.id == top.id
                Button {
                    withAnimation(
                        DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)
                    ) {
                        topID = card.id
                    }
                } label: {
                    VStack(spacing: 0) {
                        Text(verbatim: card.teamAbbrev)
                            .font(.callout.weight(.heavy))
                            .fontWidth(.condensed)
                        if let years = card.shortYears {
                            Text(verbatim: years)
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                        }
                    }
                    .fixedSize()
                    .foregroundStyle(isTop ? Color.black : DesignTokens.Colors.textPrimary)
                    .padding(.horizontal, DesignTokens.Spacing.sm)
                    .frame(maxWidth: fills ? .infinity : nil, minHeight: 46)
                    .background(
                        isTop
                            ? AnyShapeStyle(.white)
                            : AnyShapeStyle(DesignTokens.Colors.surfaceChip),
                        in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(card.teamName), \(card.stint?.yearsLabel ?? "now")")
                .accessibilityHint("Shows this card")
                .accessibilityAddTraits(isTop ? .isSelected : [])
                .accessibilityIdentifier("player-deck-team-\(card.teamAbbrev)")
            }
        }
    }

    private func teamLink(_ card: PlayerCardModel) -> some View {
        Button {
            onOpenTeam(card)
        } label: {
            HStack(spacing: DesignTokens.Spacing.sm) {
                if let team = card.team { TeamIconView(team: team, size: 24) }
                Text("\(String(card.stint?.lastSeason ?? 0)) \(card.teamName) depth chart")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold))
            }
            .foregroundStyle(DesignTokens.Colors.textPrimary)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("player-card-team-strip")
    }
}
