import SwiftUI
import UIKit

/// A team's helmet render, cropped from its current home kit. Draws nothing for a team without
/// one. `facingLeft` mirrors it so two helmets can face each other.
struct TeamHelmetView: View {
    let teamId: String
    var facingLeft = false

    var body: some View {
        let name = "helmet-\(teamId)"
        if UIImage(named: name) != nil {
            Image(name)
                .resizable()
                .scaledToFit()
                .scaleEffect(x: facingLeft ? -1 : 1)
                .accessibilityHidden(true)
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
            if let opponent = game.opponent, !game.isBye {
                TeamHelmetView(teamId: opponent.id)
                    .frame(height: 84)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 24)
                    .padding(.trailing, DesignTokens.Spacing.xs)
            }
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
                    Text(verbatim: opponent.abbrev)
                        .font(.system(size: 44, weight: .heavy))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(label)
                        .padding(.horizontal, DesignTokens.Spacing.sm)
                }
                Spacer(minLength: DesignTokens.Spacing.sm)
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
/// to kickoff between them. The countdown refreshes every minute and only appears when the
/// game has a scheduled kickoff time. The card is the one place the look uses a gradient.
struct NextGameCard: View {
    let game: ScheduleGame
    let teamId: String
    let teamColors: JerseyColors?
    let dateLabel: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
                HStack(spacing: 0) {
                    if !dynamicTypeSize.isAccessibilitySize {
                        TeamHelmetView(teamId: opponent.id).frame(height: 84)
                    }
                    countdown.frame(maxWidth: .infinity)
                    if !dynamicTypeSize.isAccessibilitySize {
                        TeamHelmetView(teamId: teamId, facingLeft: true).frame(height: 84)
                    }
                }
            }
            .padding(DesignTokens.Spacing.md)
            .background(
                LinearGradient(
                    colors: [Color(hex: opponentPrimary), Color(hex: ownPrimary)],
                    startPoint: .leading, endPoint: .trailing),
                in: RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
            )
            // A scrim so white text holds against any pair of team colors.
            .overlay {
                RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                    .fill(Color.black.opacity(0.22))
                    .allowsHitTesting(false)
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
                        tile(remaining.days, "days")
                        tile(remaining.hours, "hours")
                        tile(remaining.minutes, "min")
                    }
                } else {
                    Text("Kickoff").font(.title3.weight(.heavy)).foregroundStyle(.white)
                }
            }
        }
    }

    private func tile(_ value: Int, _ unit: String) -> some View {
        VStack(spacing: 0) {
            Text(verbatim: String(format: "%02d", value))
                .font(.system(size: 28, weight: .heavy).monospacedDigit())
            Text(verbatim: unit).font(.caption2.weight(.semibold))
        }
        .foregroundStyle(.white)
        .frame(minWidth: 52, minHeight: 56)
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
        }
        return parts.joined(separator: ", ")
    }
}
