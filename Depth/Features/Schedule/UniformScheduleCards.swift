import SwiftUI
import UIKit

/// A team's helmet render, cropped from its current home kit. Draws nothing for a team without
/// one. `facingLeft` mirrors it so two helmets can face each other. The render is flat, so the
/// shell's highlight, underside and shadow are painted over it here. `outline` rings the
/// silhouette, for grounds that can match the shell's own color.
struct TeamHelmetView: View {
    let teamId: String
    var facingLeft = false
    var outline: Color?
    var outlineWidth: CGFloat = 1.5

    private static let outlineSteps = 12

    var body: some View {
        let name = "helmet-\(teamId)"
        if UIImage(named: name) != nil {
            Image(name)
                .resizable()
                .scaledToFit()
                .overlay { shading.mask { Image(name).resizable().scaledToFit() } }
                .background { if let outline { ring(name, color: outline) } }
                .scaleEffect(x: facingLeft ? -1 : 1)
                // Without this the shadow falls from each layer separately and buries the ring.
                .compositingGroup()
                .shadow(color: .black.opacity(0.45), radius: 5, y: 5)
                .accessibilityHidden(true)
        }
    }

    /// The silhouette in one color, offset around a circle so it shows as an even edge.
    private func ring(_ name: String, color: Color) -> some View {
        ZStack {
            ForEach(0..<Self.outlineSteps, id: \.self) { step in
                let angle = Double(step) / Double(Self.outlineSteps) * 2 * .pi
                Image(name)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .offset(
                        x: outlineWidth * cos(angle), y: outlineWidth * sin(angle))
            }
        }
        .foregroundStyle(color)
    }

    private var shading: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.42),
                    .init(color: .black.opacity(0.42), location: 1),
                ],
                startPoint: UnitPoint(x: 0.4, y: 0), endPoint: UnitPoint(x: 0.55, y: 1))
            EllipticalGradient(
                stops: [
                    .init(color: .white.opacity(0.5), location: 0),
                    .init(color: .white.opacity(0.14), location: 0.45),
                    .init(color: .clear, location: 1),
                ],
                center: UnitPoint(x: 0.4, y: 0.12), startRadiusFraction: 0,
                endRadiusFraction: 0.42)
        }
    }
}

/// The uniform look's game card: the opponent's solid color, its helmet, a large opponent code
/// and a darker footer with the result or kickoff. A bye is the team's own end of the field.
/// Cards are square-cornered so the text in their corners has room.
struct UniformGameCard: View {
    let game: ScheduleGame
    let teamId: String
    let dateLabel: String
    /// Shown in place of the date when there is no score to show.
    var missingResultLabel: String?

    static let minHeight: CGFloat = 150

    private var primary: String { game.opponent?.colors.primary ?? "#2A2C33" }
    private var labelHex: String { TeamLook.label(on: primary) }
    private var label: Color { Color(hex: labelHex) }
    /// Pushes the ground away from the label: darker under white text, lighter under black.
    private var footerFill: Color {
        (relativeLuminance(labelHex) > 0.5 ? Color.black : .white).opacity(0.32)
    }

    /// The badge already names the result, so the score stands alone beside it.
    private var score: String? {
        guard game.result != nil, let team = game.teamScore, let opponent = game.opponentScore
        else { return nil }
        return "\(team)-\(opponent)"
    }

    var body: some View {
        if game.isBye {
            ByeWeekCard(weekTitle: game.weekTitle, teamId: teamId)
        } else {
            gameCard
        }
    }

    private var gameCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(game.weekTitle + (game.isHome ? ", home" : ", away"))
                .font(.caption.weight(.bold))
                .foregroundStyle(label)
                .padding(.horizontal, DesignTokens.Spacing.md)
                .padding(.top, DesignTokens.Spacing.md)
            if let opponent = game.opponent {
                // The code keeps its own column so the helmet never covers it.
                HStack(spacing: DesignTokens.Spacing.xs) {
                    Text(verbatim: opponent.abbrev)
                        .font(.system(size: 50, weight: .black).width(.condensed))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .foregroundStyle(label)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    TeamHelmetView(teamId: opponent.id, outline: label)
                        .frame(width: 84, height: 80)
                }
                .padding(.leading, DesignTokens.Spacing.md)
                .padding(.trailing, DesignTokens.Spacing.sm)
            }
            Spacer(minLength: DesignTokens.Spacing.xs)
            footer
        }
        .frame(maxWidth: .infinity, minHeight: Self.minHeight, alignment: .topLeading)
        .background(Color(hex: primary))
    }

    private var footer: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            if let result = game.result {
                Text(verbatim: result.rawValue)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.black)
                    .frame(width: 24, height: 24)
                    .background(badge(result), in: Circle())
            }
            Text(verbatim: score ?? missingResultLabel ?? dateLabel)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(label)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if score != nil || missingResultLabel != nil {
                Text(verbatim: dateLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(label)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .frame(maxWidth: .infinity)
        .background(footerFill)
    }

    private func badge(_ result: ScheduleResult) -> Color {
        switch result {
        case .win: DesignTokens.Colors.statusWin
        case .loss: DesignTokens.Colors.statusInjured
        case .tie: DesignTokens.Colors.textMuted
        }
    }
}

/// A week off: the empty field at home, mown turf and yard lines running into the team's own
/// end zone.
private struct ByeWeekCard: View {
    let weekTitle: String
    let teamId: String

    @Environment(\.teamLook) private var look

    private static let endZoneHeight: CGFloat = 44
    private static let goalLine: CGFloat = 3
    private static let stripes = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: weekTitle)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, DesignTokens.Spacing.md)
                .padding(.top, DesignTokens.Spacing.md)
            Text("BYE")
                .font(.system(size: 50, weight: .black).width(.condensed))
                .foregroundStyle(.white.opacity(0.92))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Color.clear.frame(height: Self.endZoneHeight)
        }
        .frame(
            maxWidth: .infinity, minHeight: UniformGameCard.minHeight, maxHeight: .infinity,
            alignment: .topLeading
        )
        .background { field }
        .clipped()
    }

    private var field: some View {
        Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(DesignTokens.Colors.paintedField1))
            let goalY = size.height - Self.endZoneHeight
            let stripe = goalY / CGFloat(Self.stripes)
            for index in 0..<Self.stripes {
                let top = CGFloat(index) * stripe
                if !index.isMultiple(of: 2) {
                    context.fill(
                        Path(CGRect(x: 0, y: top, width: size.width, height: stripe)),
                        with: .color(DesignTokens.Colors.paintedField2))
                }
                if index > 0 {
                    context.fill(
                        Path(CGRect(x: 0, y: top, width: size.width, height: 1)),
                        with: .color(.white.opacity(0.4)))
                }
            }
            let band = CGRect(x: 0, y: goalY, width: size.width, height: Self.endZoneHeight)
            if let look {
                EndZonePainter(look: look, teamName: teamId.capitalized, teamId: teamId)
                    .draw(in: context, rect: band, goalLine: Self.goalLine, goalIsBelow: false)
            }
            context.fill(
                Path(CGRect(x: 0, y: goalY, width: size.width, height: Self.goalLine)),
                with: .color(.white.opacity(0.92)))
        }
        .overlay { FieldGrain.blades.resizable(resizingMode: .tile) }
        .accessibilityHidden(true)
    }
}

/// The next game, above the schedule: both teams' helmets facing each other with a countdown
/// to kickoff between them. The countdown refreshes every minute; a game with no kickoff time
/// yet counts whole days instead. The card is the one place the look uses a gradient.
struct NextGameCard: View {
    let game: ScheduleGame
    let teamId: String
    let teamColors: JerseyColors?
    let dateLabel: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.teamLook) private var look

    private var opponentPrimary: String { game.opponent?.colors.primary ?? "#2A2C33" }
    private var ownPrimary: String { teamColors?.primary ?? "#101820" }

    var body: some View {
        if let opponent = game.opponent {
            VStack(spacing: DesignTokens.Spacing.sm) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: "\(game.weekTitle) \(game.opponentLine(for: opponent))")
                        .font(.headline.weight(.heavy))
                    Spacer(minLength: DesignTokens.Spacing.sm)
                    Text(verbatim: dateLabel)
                        .font(.caption.weight(.semibold))
                        .multilineTextAlignment(.trailing)
                }
                .foregroundStyle(.white)
                HStack(spacing: DesignTokens.Spacing.xs) {
                    if !dynamicTypeSize.isAccessibilitySize {
                        TeamHelmetView(teamId: opponent.id, outline: .white)
                            .frame(maxWidth: 88, maxHeight: 80, alignment: .leading)
                    }
                    countdown.layoutPriority(1).frame(maxWidth: .infinity)
                    if !dynamicTypeSize.isAccessibilitySize {
                        TeamHelmetView(teamId: teamId, facingLeft: true, outline: .white)
                            .frame(maxWidth: 88, maxHeight: 80, alignment: .trailing)
                    }
                }
            }
            .padding(DesignTokens.Spacing.md)
            .background {
                let shape = Rectangle()
                // A scrim over the gradient, so white text holds on any pair of team colors.
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(
                                color: Color(hex: TeamLook.groundForWhiteText(opponentPrimary)),
                                location: 0.08),
                            .init(color: Color(hex: look?.highlight ?? ownPrimary), location: 0.7),
                            .init(color: Color(hex: look?.surface ?? ownPrimary), location: 1),
                        ],
                        startPoint: .leading, endPoint: .trailing)
                )
                .overlay { shape.fill(Color.black.opacity(0.22)) }
                .overlay { shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 1) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel(now: Date()))
            .accessibilityIdentifier("schedule-next-game")
        }
    }

    @ViewBuilder
    private var countdown: some View {
        if let kickoff = game.kickoff {
            TimelineView(.everyMinute) { context in
                if let remaining = KickoffCountdown(until: kickoff, now: context.date) {
                    HStack(spacing: DesignTokens.Spacing.xs) {
                        tile("\(remaining.days)", remaining.dayUnit)
                        tile(String(format: "%02d", remaining.hours), remaining.hourUnit)
                        tile(String(format: "%02d", remaining.minutes), "min")
                    }
                } else {
                    Text("Kickoff").font(.title3.weight(.heavy)).foregroundStyle(.white)
                }
            }
        } else {
            TimelineView(.everyMinute) { context in
                if let days = game.daysUntil(now: context.date) {
                    if days == 0 {
                        Text("Today").font(.title2.weight(.heavy)).foregroundStyle(.white)
                    } else {
                        tile("\(days)", days == 1 ? "day" : "days", width: 96)
                    }
                }
            }
        }
    }

    private func tile(_ value: String, _ unit: String, width: CGFloat = 60) -> some View {
        VStack(spacing: 0) {
            Text(verbatim: value)
                .font(.system(size: 38, weight: .heavy).width(.condensed).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(verbatim: unit).font(.caption.weight(.semibold))
        }
        .foregroundStyle(.white)
        .frame(minWidth: 44, maxWidth: width, minHeight: 72)
        .background(
            Color.black.opacity(0.3), in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
    }

    private func accessibilityLabel(now: Date) -> String {
        guard let opponent = game.opponent else { return "Next game" }
        var parts = [
            "Next game", "\(game.weekTitle) \(game.opponentLine(for: opponent))", dateLabel,
        ]
        if let kickoff = game.kickoff, let remaining = KickoffCountdown(until: kickoff, now: now) {
            parts.append("kickoff in \(remaining.spoken)")
        } else if game.kickoff == nil, let days = game.daysUntil(now: now) {
            parts.append(days == 0 ? "today" : days == 1 ? "in 1 day" : "in \(days) days")
        }
        return parts.joined(separator: ", ")
    }
}
