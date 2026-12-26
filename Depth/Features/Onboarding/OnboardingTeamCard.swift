import SwiftUI

/// A team as a tile in the uniform look: its card art, the name in the lower corner and its
/// bright color along the bottom edge.
struct OnboardingTeamCard: View {
    let team: Team
    let title: String
    var minHeight: CGFloat = 108
    var isSelected = false
    /// Shown in place of the check on a selected card.
    var tag: String?

    private var look: TeamLook { TeamLook(colors: team.colors.jersey, teamId: team.id) }

    var body: some View {
        let look = look
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
        Text(title)
            .font(.headline.weight(.heavy).width(.condensed))
            .foregroundStyle(.white)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .padding(DesignTokens.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .bottomLeading)
            .background { TeamArtView.card(look) }
            .overlay(alignment: .bottom) {
                Color(hex: look.bright).frame(height: 4)
            }
            .clipShape(shape)
            .overlay {
                if isSelected {
                    shape.strokeBorder(Color(hex: look.bright), lineWidth: 3)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isSelected, let tag {
                    Text(tag)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, DesignTokens.Spacing.sm)
                        .padding(.vertical, DesignTokens.Spacing.xs)
                        .background(.black.opacity(0.8), in: Capsule())
                        .padding(DesignTokens.Spacing.sm)
                        .accessibilityHidden(true)
                } else if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Color(hex: look.onBright), Color(hex: look.bright))
                        .padding(DesignTokens.Spacing.sm)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(shape)
    }
}

/// The welcome screen's backdrop: three staggered columns of team tiles fading into the
/// ground below them.
struct OnboardingTeamWall: View {
    let teams: [Team]

    private static let rows = 4
    private static let tileHeight: CGFloat = 120
    private static let stagger: [CGFloat] = [-48, -8, -72]

    var body: some View {
        HStack(alignment: .top, spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
            ForEach(0..<3, id: \.self) { column in
                VStack(spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
                    ForEach(tiles(in: column)) { team in
                        OnboardingTeamCard(
                            team: team, title: team.abbrev, minHeight: Self.tileHeight)
                    }
                }
                .offset(y: Self.stagger[column])
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .clipped()
        .mask {
            LinearGradient(
                stops: [.init(color: .black, location: 0.45), .init(color: .clear, location: 1)],
                startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func tiles(in column: Int) -> [Team] {
        let sorted = teams.sorted { $0.abbrev < $1.abbrev }
        return Array(
            sorted.enumerated().filter { $0.offset % 3 == column }.map(\.element)
                .prefix(Self.rows))
    }
}
