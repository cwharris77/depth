import SwiftUI

/// One team's place in the playoffs in that team's colors: the way into the bracket, and the
/// line at the top of it.
struct PlayoffCard: View {
    let picture: PlayoffPicture
    let teamId: String?
    let isOwn: Bool
    var opensBracket = false
    var minHeight: CGFloat = 76

    var body: some View {
        let team = teamId.flatMap { picture.standing(of: $0)?.team }
        let look =
            team.map { TeamLook(colors: $0.colors.jersey, teamId: $0.id) } ?? TeamLook.neutral
        let headline = PlayoffHeadline(picture: picture, teamId: teamId, isOwn: isOwn)
        HStack(spacing: 12) {
            if let team {
                TeamHelmetView(teamId: team.id, outline: .white.opacity(0.8), outlineWidth: 1)
                    .frame(width: 54, height: 50)
            } else {
                LombardiTrophy().frame(width: 30, height: 50)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: headline.title).font(.title3.weight(.black))
                Text(verbatim: headline.detail).font(.footnote.weight(.semibold))
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if opensBracket {
                Image(systemName: "chevron.right").font(.body.weight(.bold))
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, DesignTokens.Spacing.xs)
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .background { TeamStripGround(look: look, surface: .header, artWidth: 0.4, strength: 0.5) }
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(team.map { "\($0.name), " } ?? "")\(headline.title), \(headline.detail)")
    }
}

/// The card on the Feed and the Schedule. The page presents the bracket, outside its own
/// `refreshable`, so the bracket doesn't inherit pull to refresh.
struct PlayoffEntryCard: View {
    let picture: PlayoffPicture
    let teamId: String?
    let identifier: String
    let onOpen: (PlayoffPictureViewModel) -> Void

    var body: some View {
        Button {
            onOpen(
                DepthEnvironment.playoffPicture.viewModel(season: picture.season, teamId: teamId))
        } label: {
            PlayoffCard(
                picture: picture, teamId: teamId,
                isOwn: teamId == DepthEnvironment.userSettingsStore.favoriteTeamId,
                opensBracket: true
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the playoff bracket")
        .accessibilityIdentifier(identifier)
    }
}

/// Keeps the shared picture current while a page that shows the card is on screen.
private struct PlayoffPictureRefresh: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    let isOn: Bool

    func body(content: Content) -> some View {
        let runs = isOn && scenePhase == .active && DepthEnvironment.isBracketRedesignEnabled
        content.task(id: runs) {
            if runs { await DepthEnvironment.playoffPicture.refresh() }
        }
    }
}

extension View {
    func refreshesPlayoffPicture(_ isOn: Bool = true) -> some View {
        modifier(PlayoffPictureRefresh(isOn: isOn))
    }
}

extension DepthEnvironment {
    /// The picture to put a card up for: from mid-November until the season's last game is weeks
    /// past, once there is a field to show.
    @MainActor static var playoffCardPicture: PlayoffPicture? {
        guard isBracketRedesignEnabled, let picture = playoffPicture.picture, picture.hasField
        else { return nil }
        return picture
    }
}
