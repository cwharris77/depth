import SwiftUI

/// Which part of the bracket is on screen, 0 for the AFC through 2 for the NFC. Its own object so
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
            let part = proxy.size.width / 3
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
        let bar = CGSize(width: (size.width * 0.085).rounded(), height: (size.height - 26) / 12)
        let game = bar.height * 2
        let part = size.width / 3
        // Leading edges of the three columns on the AFC's side; the NFC's mirror them.
        let columns = [8, (part - bar.width) / 2, part - bar.width - 8]
        let bottom = size.height - 19
        let middle = (top + bottom) / 2
        let sides =
            [(layout.columns.prefix(3).map { $0 }, false)]
            + [(layout.columns.suffix(3).reversed().map { $0 }, true)]

        for (side, isMirrored) in sides {
            func x(_ value: CGFloat) -> CGFloat { isMirrored ? size.width - value : value }
            for (index, column) in side.enumerated() {
                let centers = centers(
                    count: column.tiles.count, round: index, top: top + game / 2,
                    bottom: bottom - game / 2)
                for (tile, center) in zip(column.tiles, centers) {
                    let left = isMirrored ? size.width - columns[index] - bar.width : columns[index]
                    switch tile {
                    case .bye(let team):
                        fill(
                            team, isOut: false,
                            CGRect(
                                origin: CGPoint(x: left, y: center - bar.height / 2), size: bar),
                            in: context)
                    case .matchup(let matchup):
                        for (row, team) in [matchup.away, matchup.home].enumerated() {
                            let y = center - bar.height + CGFloat(row) * bar.height
                            fill(
                                team,
                                isOut: matchup.winnerId != nil
                                    && matchup.winnerId != team?.team.id,
                                CGRect(origin: CGPoint(x: left, y: y), size: bar), in: context)
                        }
                    }
                }
                // Each round joins the next, and the last joins the Super Bowl.
                guard index > 0 else { continue }
                let start = columns[index] + bar.width
                let end = index == 1 ? columns[2] : (size.width - bar.width) / 2
                let turn = (start + end) / 2
                var line = Path()
                for center in centers {
                    line.move(to: CGPoint(x: x(start), y: center))
                    line.addLine(to: CGPoint(x: x(turn), y: center))
                    line.addLine(to: CGPoint(x: x(turn), y: middle))
                    line.addLine(to: CGPoint(x: x(end), y: middle))
                }
                context.stroke(line, with: .color(.white.opacity(0.35)), lineWidth: 1)
            }
        }
        let trophy = CGRect(
            x: (size.width - bar.width) / 2, y: middle - bar.height - 3, width: bar.width,
            height: game + 6)
        context.fill(
            Path(roundedRect: trophy, cornerRadius: 2),
            with: .color(DesignTokens.Colors.trophySilverLight))
    }

    private func centers(count: Int, round: Int, top: CGFloat, bottom: CGFloat) -> [CGFloat] {
        guard count > 1 else { return [(top + bottom) / 2] }
        // The second round sits between the first round's games.
        let inset = round == 1 ? (bottom - top) / 6 : 0
        let step = (bottom - top - inset * 2) / CGFloat(count - 1)
        return (0..<count).map { top + inset + CGFloat($0) * step }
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

/// The three parts a narrow window shows one at a time.
enum BracketPart: String, CaseIterable, Identifiable {
    case afc, final, nfc

    var id: Self { self }

    var title: String {
        switch self {
        case .afc: "AFC"
        case .final: "Super Bowl"
        case .nfc: "NFC"
        }
    }

    init(conference: String?) {
        self =
            switch conference {
            case "AFC": .afc
            case "NFC": .nfc
            default: .final
            }
    }
}
