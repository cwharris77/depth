import SwiftUI
import UIKit

/// A team's helmet render, cropped from its current home kit. Draws nothing for a team without
/// one. `facingLeft` mirrors it so two helmets can face each other. The render is flat, so the
/// shell's highlight, underside and shadow are painted over it here.
struct TeamHelmetView: View {
    let teamId: String
    var facingLeft = false

    var body: some View {
        let name = "helmet-\(teamId)"
        if UIImage(named: name) != nil {
            Image(name)
                .resizable()
                .scaledToFit()
                .overlay { shading.mask { Image(name).resizable().scaledToFit() } }
                .scaleEffect(x: facingLeft ? -1 : 1)
                .shadow(color: .black.opacity(0.45), radius: 5, y: 5)
                .accessibilityHidden(true)
        }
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
/// and a darker footer with the result or kickoff. A bye is a quiet card.
struct UniformGameCard: View {
    let game: ScheduleGame
    let resultLabel: String?
    let dateLabel: String

    private var primary: String { game.opponent?.colors.primary ?? "#2A2C33" }
    private var label: Color { Color(hex: readableTextOn(primary)) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(hex: primary)
            VStack(alignment: .leading, spacing: 0) {
                Text(game.weekTitle + (game.isBye ? "" : game.isHome ? ", home" : ", away"))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(label.opacity(0.85))
                    .padding(.horizontal, DesignTokens.Spacing.sm)
                    .padding(.top, DesignTokens.Spacing.sm)
                if game.isBye {
                    Text("BYE")
                        .font(.system(size: 34, weight: .heavy))
                        .foregroundStyle(label)
                        .padding(.horizontal, DesignTokens.Spacing.sm)
                        .padding(.top, DesignTokens.Spacing.xs)
                } else if let opponent = game.opponent {
                    // The code keeps its own column so the helmet never covers it.
                    HStack(spacing: DesignTokens.Spacing.xs) {
                        Text(verbatim: opponent.abbrev)
                            .font(.system(size: 50, weight: .black).width(.condensed))
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                            .foregroundStyle(label)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        TeamHelmetView(teamId: opponent.id)
                            .frame(width: 92, height: 84)
                    }
                    .padding(.leading, DesignTokens.Spacing.sm)
                    .padding(.trailing, DesignTokens.Spacing.xs)
                }
                Spacer(minLength: DesignTokens.Spacing.xs)
                if !game.isBye { footer }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
    }

    private var footer: some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            if let result = game.result {
                Text(verbatim: result.rawValue)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.black)
                    .frame(width: 24, height: 24)
                    .background(badge(result), in: Circle())
            }
            Text(verbatim: resultLabel ?? dateLabel)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(label)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if resultLabel != nil {
                Text(verbatim: dateLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(label.opacity(0.85))
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.vertical, DesignTokens.Spacing.xs)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.32))
    }

    private func badge(_ result: ScheduleResult) -> Color {
        switch result {
        case .win: DesignTokens.Colors.statusWin
        case .loss: DesignTokens.Colors.statusInjured
        case .tie: DesignTokens.Colors.textMuted
        }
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
                        TeamHelmetView(teamId: opponent.id)
                            .frame(maxWidth: 88, maxHeight: 80, alignment: .leading)
                    }
                    countdown.layoutPriority(1).frame(maxWidth: .infinity)
                    if !dynamicTypeSize.isAccessibilitySize {
                        TeamHelmetView(teamId: teamId, facingLeft: true)
                            .frame(maxWidth: 88, maxHeight: 80, alignment: .trailing)
                    }
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.sm)
            .padding(.vertical, DesignTokens.Spacing.md)
            .background {
                let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                // A scrim over the gradient, so white text holds on any pair of team colors.
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color(hex: opponentPrimary), location: 0.08),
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
                        tile("\(remaining.days)", "days")
                        tile(String(format: "%02d", remaining.hours), "hours")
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
