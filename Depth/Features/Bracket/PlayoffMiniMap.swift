import SwiftUI

/// Which part of the bracket is on screen, 0 for the AFC through 4 for the NFC. Its own object so
/// that following a finger redraws only the frame over the map.
@Observable
@MainActor
final class BracketPosition {
    var progress: CGFloat = 0
}

/// The whole bracket in miniature, a bar for each team in its color, with a frame over the part
/// on screen. Tapping a part goes to it.
struct PlayoffMiniMap: View {
    let layout: BracketLayout
    let teamId: String?
    let selected: BracketPart
    let position: BracketPosition
    let height: CGFloat
    let onSelect: (BracketPart) -> Void

    var body: some View {
        GeometryReader { proxy in
            let part = proxy.size.width / CGFloat(BracketPart.allCases.count)
            ZStack(alignment: .topLeading) {
                Frame(position: position, width: part)
                Canvas { context, size in draw(in: context, size: size) }
                    .accessibilityHidden(true)
                HStack(spacing: 0) {
                    ForEach(BracketPart.allCases) { choice in
                        Button {
                            onSelect(choice)
                        } label: {
                            Text(verbatim: choice.title)
                                .font(.caption2.weight(.heavy))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .padding(.bottom, DesignTokens.Spacing.xs)
                                .frame(width: part, height: proxy.size.height, alignment: .bottom)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(choice == selected ? .isSelected : [])
                        .accessibilityIdentifier("bracket-part-\(choice.rawValue)")
                    }
                }
            }
        }
        .frame(height: height)
        .background(
            .black.opacity(0.25), in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
    }

    private struct Frame: View {
        let position: BracketPosition
        let width: CGFloat

        var body: some View {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                .fill(.white.opacity(0.12))
                .strokeBorder(.white, lineWidth: 2)
                .frame(width: width)
                .offset(x: position.progress * width)
                .accessibilityHidden(true)
        }
    }

    private func draw(in context: GraphicsContext, size: CGSize) {
        let top: CGFloat = 7
        let bar = CGSize(width: (size.width * 0.062).rounded(), height: (size.height - 26) / 12)
        let part = size.width / CGFloat(BracketPart.allCases.count)
        let bottom = size.height - 19

        for (index, choice) in BracketPart.allCases.enumerated() {
            let columns = columns(of: choice)
            let gap: CGFloat = 5
            let width = CGFloat(columns.count) * (bar.width + gap) - gap
            var x = CGFloat(index) * part + (part - width) / 2
            for tiles in columns {
                let slot = (bottom - top) / CGFloat(max(tiles.count, 1))
                for (row, tile) in tiles.enumerated() {
                    let center = top + slot * (CGFloat(row) + 0.5)
                    switch tile {
                    case .bye(let team):
                        fill(
                            team, isOut: false,
                            CGRect(
                                origin: CGPoint(x: x, y: center - bar.height / 2), size: bar),
                            in: context)
                    case .matchup(let matchup):
                        for (line, team) in [matchup.away, matchup.home].enumerated() {
                            let y = center - bar.height + CGFloat(line) * bar.height
                            fill(
                                team,
                                isOut: matchup.winnerId != nil
                                    && matchup.winnerId != team?.team.id,
                                CGRect(origin: CGPoint(x: x, y: y), size: bar), in: context)
                        }
                    }
                }
                x += bar.width + gap
            }
        }
    }

    /// The tiles a page shows, one array for each column of its miniature.
    private func columns(of part: BracketPart) -> [[BracketLayout.Tile]] {
        func tiles(_ round: PostseasonRoundKind, _ conference: String?) -> [BracketLayout.Tile] {
            layout.columns.first { $0.round == round && $0.conference == conference }?.tiles ?? []
        }
        return switch part {
        case .afc: [tiles(.wildCard, "AFC"), tiles(.divisional, "AFC")]
        case .afcTitle: [tiles(.conference, "AFC")]
        case .nfcTitle: [tiles(.conference, "NFC")]
        case .nfc: [tiles(.divisional, "NFC"), tiles(.wildCard, "NFC")]
        case .superBowl: [tiles(.superBowl, nil)]
        }
    }

    private func fill(
        _ team: BracketTeam?, isOut: Bool, _ rect: CGRect, in context: GraphicsContext
    ) {
        let shape = Path(roundedRect: rect.insetBy(dx: 0, dy: 0.25), cornerRadius: 1.5)
        guard let team, !isOut else {
            context.fill(shape, with: .color(.white.opacity(0.16)))
            return
        }
        let look = TeamLook(colors: team.team.colors.jersey, teamId: team.team.id)
        context.fill(shape, with: .color(Color(hex: look.surface)))
        let isMine = team.team.id == teamId
        context.stroke(
            shape,
            with: .color(isMine ? Color(hex: look.brightMark) : .white.opacity(0.5)),
            lineWidth: isMine ? 1.5 : 0.5)
    }
}

/// The parts a narrow window shows one at a time, laid out as the bracket is: each conference
/// runs in toward the Super Bowl from its own side.
enum BracketPart: String, CaseIterable, Identifiable {
    case afc, afcTitle, superBowl, nfcTitle, nfc

    var id: Self { self }

    var title: String {
        switch self {
        case .afc: "AFC"
        case .afcTitle: "AFC Title"
        case .superBowl: "Super Bowl"
        case .nfcTitle: "NFC Title"
        case .nfc: "NFC"
        }
    }

    init(conference: String?) {
        self =
            switch conference {
            case "AFC": .afc
            case "NFC": .nfc
            default: .superBowl
            }
    }

    static func title(of conference: String) -> BracketPart {
        conference == "NFC" ? .nfcTitle : .afcTitle
    }
}
