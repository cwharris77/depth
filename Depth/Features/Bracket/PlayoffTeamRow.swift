import SwiftUI

/// A team's art over its color, for a strip whose text sits on the leading side.
struct TeamStripGround: View {
    let look: TeamLook
    var surface = ArtSurface.uniformCard
    /// How much of the width the art covers, from the trailing edge.
    var artWidth: CGFloat = 0.56
    var strength: Double = 0.9

    var body: some View {
        Color(hex: look.surface)
            .overlay {
                GeometryReader { proxy in
                    TeamArtView(look: look, surface: surface, ground: .flat(look.surface))
                        .frame(width: proxy.size.width * artWidth)
                        .mask {
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.08),
                                    .init(color: .black, location: 0.7),
                                ],
                                startPoint: .leading, endPoint: .trailing)
                        }
                        .opacity(strength)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .clipped()
    }
}

/// The mark beside a team that is sure of a playoff spot.
struct ClinchedMark: View {
    var body: some View {
        Image(systemName: "checkmark.circle.fill")
            .symbolRenderingMode(.palette)
            .foregroundStyle(DesignTokens.Colors.onAccent, .white)
    }
}

/// One team's line in a bracket tile.
struct PlayoffTeamRow: View {
    @Environment(\.depthChrome) private var chrome
    let team: BracketTeam
    var standing: PlayoffStanding?
    /// A score, or "BYE".
    var trailing: String?
    /// The team lost this game, and its color drains away once `isSettled`.
    var isOut = false
    var isSettled = true

    static let minHeight: CGFloat = 38

    var body: some View {
        let look = TeamLook(colors: team.team.colors.jersey, teamId: team.team.id)
        HStack(spacing: 6) {
            Text(verbatim: team.seed.map(String.init) ?? "")
                .font(.caption.weight(.bold))
                .frame(minWidth: 9)
            TeamHelmetView(teamId: team.team.id, outline: .white.opacity(0.8), outlineWidth: 0.75)
                .frame(width: 31, height: 30)
                .opacity(isOut ? 0.45 : 1)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: team.team.abbrev)
                    .font(.subheadline.weight(.black))
                    .lineLimit(1)
                if let standing {
                    HStack(spacing: 3) {
                        Text(verbatim: standing.record)
                        if standing.hasClinched { ClinchedMark() }
                    }
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                }
            }
            .fixedSize()
            Spacer(minLength: 0)
            if let trailing {
                Text(verbatim: trailing)
                    .font(.body.weight(isOut ? .medium : .heavy))
                    .monospacedDigit()
                    .fixedSize()
            }
        }
        .foregroundStyle(isOut ? chrome.mutedText : .white)
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, minHeight: Self.minHeight)
        .background {
            if !isOut || !isSettled {
                TeamStripGround(look: look, strength: trailing == nil ? 0.9 : 0.4)
                    .transition(.opacity)
            }
        }
    }
}

/// One game, or a slot waiting for its teams.
struct PlayoffTile: View {
    @Environment(\.depthChrome) private var chrome
    let round: PostseasonRoundKind
    let matchup: BracketMatchup
    let picture: PlayoffPicture
    /// The reader's team's color when this is its game.
    var ring: Color?
    /// The visitor beside the host instead of above it.
    var isWide = false
    let isSettled: Bool
    let onOpen: (BracketMatchup) -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Spacing.sm)
        TimelineView(.everyMinute) { context in
            Button {
                onOpen(matchup)
            } label: {
                VStack(spacing: 0) {
                    if let strip = strip(now: context.date) {
                        Text(verbatim: strip)
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, DesignTokens.Spacing.xs)
                            .frame(maxWidth: .infinity, minHeight: 20)
                            .background(
                                matchup.isBeingPlayed(now: context.date)
                                    ? DesignTokens.Colors.conferenceAFC : .clear)
                    }
                    rows
                }
                .foregroundStyle(.white)
                .background(chrome.card)
                .clipShape(shape)
                .overlay {
                    if let ring {
                        shape.stroke(ring, lineWidth: 2)
                    } else if round == .superBowl {
                        shape.stroke(DesignTokens.Colors.trophySilverLight, lineWidth: 2)
                    } else {
                        shape.strokeBorder(.white.opacity(0.16), lineWidth: 1)
                    }
                }
                .contentShape(shape)
            }
            .buttonStyle(TileButtonStyle())
            .disabled(!isOpenable)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label(now: context.date))
            .accessibilityAddTraits(isOpenable ? .isButton : [])
            .accessibilityAction { if isOpenable { onOpen(matchup) } }
        }
        .accessibilityIdentifier("playoff-game-\(matchup.id)")
    }

    private var isOpenable: Bool { matchup.home != nil && matchup.away != nil }

    @ViewBuilder private var rows: some View {
        if isWide {
            HStack(spacing: 0) {
                row(matchup.away, matchup.awayScore, isTall: true)
                Rectangle().fill(.white.opacity(0.12)).frame(width: 1)
                row(matchup.home, matchup.homeScore, isTall: true)
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            row(matchup.away, matchup.awayScore)
            Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
            row(matchup.home, matchup.homeScore)
        }
    }

    @ViewBuilder
    private func row(_ team: BracketTeam?, _ score: Int?, isTall: Bool = false) -> some View {
        if let team {
            PlayoffTeamRow(
                team: team,
                standing: round == .wildCard && score == nil
                    ? picture.standing(of: team.team.id) : nil,
                trailing: score.map(String.init),
                isOut: matchup.winnerId != nil && matchup.winnerId != team.team.id,
                isSettled: isSettled
            )
            .frame(minHeight: isTall ? 60 : nil)
        } else {
            Text("TBD")
                .font(.caption.weight(.semibold))
                .foregroundStyle(chrome.mutedText)
                .padding(.horizontal, 10)
                .frame(
                    maxWidth: .infinity, minHeight: isTall ? 60 : PlayoffTeamRow.minHeight,
                    alignment: isTall ? .center : .leading)
        }
    }

    /// A first round still being projected has no date of its own worth repeating on every tile.
    private func strip(now: Date) -> String? {
        if matchup.homeScore != nil { return nil }
        if let when = matchup.whenLabel(now: now) { return when }
        return round == .wildCard
            ? nil : PostseasonCalendar.dates(of: round, season: picture.season)
    }

    private func label(now: Date) -> String {
        let sides = [(matchup.away, matchup.awayScore), (matchup.home, matchup.homeScore)].map {
            team, score in
            guard let team else { return "to be decided" }
            return [team.seed.map { "seed \($0)" }, team.team.name, score.map(String.init)]
                .compactMap { $0 }.joined(separator: " ")
        }
        return
            ([round.name(season: picture.season)] + [sides.joined(separator: " at ")]
            + [strip(now: now)].compactMap { $0 }).joined(separator: ", ")
    }
}

/// Unlike the plain style, leaves a tile that can't open yet at full strength.
private struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A team resting through the first round.
struct PlayoffByeTile: View {
    let team: BracketTeam
    let picture: PlayoffPicture
    var ring: Color?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Spacing.sm)
        PlayoffTeamRow(
            team: team, standing: picture.isProjected ? picture.standing(of: team.team.id) : nil,
            trailing: "BYE"
        )
        .clipShape(shape)
        .overlay { if let ring { shape.stroke(ring, lineWidth: 2) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(team.team.name), first-round bye")
        .accessibilityIdentifier("playoff-bye-\(team.team.id)")
    }
}

/// The teams outside one conference's projected field.
struct PlayoffRaceSection: View {
    @Environment(\.depthChrome) private var chrome
    let picture: PlayoffPicture
    let conference: String
    var namesConference = false

    var body: some View {
        let alive = picture.inTheRace(conference)
        let out = picture.eliminated(conference)
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            HStack {
                if !alive.isEmpty {
                    heading(namesConference ? "\(conference) STILL ALIVE" : "STILL ALIVE")
                }
                Spacer(minLength: 0)
                if picture.standings.contains(where: \.hasClinched) {
                    Label {
                        Text("Clinched a playoff spot")
                    } icon: {
                        ClinchedMark()
                    }
                    .labelStyle(.titleAndIcon)
                    .font(.caption.weight(.semibold))
                }
            }
            if !alive.isEmpty {
                LazyVGrid(
                    columns: Array(
                        repeating: GridItem(.flexible(), spacing: DesignTokens.Spacing.sm),
                        count: 3),
                    spacing: DesignTokens.Spacing.sm
                ) {
                    ForEach(alive) { chip($0) }
                }
            }
            if !out.isEmpty {
                heading(namesConference ? "\(conference) ELIMINATED" : "ELIMINATED")
                DepthFlowLayout(spacing: DesignTokens.Spacing.sm) {
                    ForEach(out) { standing in
                        VStack(spacing: 2) {
                            TeamHelmetView(teamId: standing.id)
                                .frame(width: 28, height: 26)
                                .saturation(0)
                                .opacity(0.7)
                            Text(verbatim: standing.team.abbrev)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(chrome.mutedText)
                                .lineLimit(1)
                        }
                        .frame(width: 34)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(standing.team.name), eliminated")
                    }
                }
            }
        }
        .foregroundStyle(.white)
    }

    private func heading(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.caption2.weight(.heavy))
            .accessibilityAddTraits(.isHeader)
    }

    private func chip(_ standing: PlayoffStanding) -> some View {
        HStack(spacing: 6) {
            TeamHelmetView(teamId: standing.id, outline: .white.opacity(0.8), outlineWidth: 0.75)
                .frame(width: 29, height: 28)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: standing.team.abbrev).font(.footnote.weight(.black))
                Text(verbatim: standing.record).font(.caption2.weight(.semibold))
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .frame(minHeight: 42)
        .background {
            TeamStripGround(
                look: TeamLook(colors: standing.team.colors.jersey, teamId: standing.id))
        }
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Spacing.sm))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(standing.team.name), \(standing.record), still alive")
    }
}
