import SwiftUI

/// A bracket game up close: both teams, when they last met, and what each has left to play while
/// the matchup is only a projection.
struct PlayoffMatchupSheet: View {
    let round: PostseasonRoundKind
    let matchup: BracketMatchup
    let picture: PlayoffPicture
    let repository: any DepthRepository

    private enum History {
        case loading, failed
        case loaded(PlayoffMatchupHistory)
    }

    @Environment(\.depthChrome) private var chrome
    @State private var history = History.loading

    var body: some View {
        DepthSheet(
            title: isProjected
                ? "Projected matchup" : round.name(season: picture.season).localizedCapitalized,
            sizing: .height(isProjected ? 380 : 330), closeIdentifier: "playoff-matchup-close"
        ) {
            ScrollView {
                VStack(spacing: DesignTokens.Spacing.md) {
                    if let home = matchup.home, let away = matchup.away {
                        HStack(spacing: 0) {
                            half(away, isHost: false, score: matchup.awayScore)
                            half(home, isHost: true, score: matchup.homeScore)
                        }
                        details(away: away.team, home: home.team)
                            .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                    }
                }
                .padding(.bottom, DesignTokens.Spacing.md)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(.white)
        .task { await load() }
        .neutralChrome()
        .accessibilityIdentifier("playoff-matchup")
    }

    private var isProjected: Bool { picture.isProjected }

    private func load() async {
        guard let away = matchup.away?.team.id, let home = matchup.home?.team.id else { return }
        history = .loading
        do {
            async let awaySchedule = repository.teamSchedule(teamId: away, season: picture.season)
            async let homeSchedule = repository.teamSchedule(teamId: home, season: picture.season)
            history = .loaded(
                PlayoffMatchupHistory(
                    away: try await awaySchedule, home: try await homeSchedule, homeId: home))
        } catch {
            guard !Task.isCancelled else { return }
            history = .failed
        }
    }

    private func half(_ team: BracketTeam, isHost: Bool, score: Int?) -> some View {
        let look = TeamLook(colors: team.team.colors.jersey, teamId: team.team.id)
        let standing = picture.standing(of: team.team.id)
        return VStack(spacing: DesignTokens.Spacing.xs) {
            TeamHelmetView(
                teamId: team.team.id, facingLeft: isHost, outline: .white.opacity(0.8),
                outlineWidth: 1
            )
            .frame(width: 70, height: 62)
            Text(verbatim: team.team.name).font(.headline.weight(.black))
            HStack(spacing: DesignTokens.Spacing.xs) {
                Text(
                    verbatim: [
                        isHost && !matchup.isNeutralSite && round != .superBowl ? "Host" : nil,
                        team.seed.map { "No. \($0)" }, standing?.record,
                    ].compactMap { $0 }.joined(separator: " · "))
                if isProjected, standing?.hasClinched == true { ClinchedMark() }
            }
            .font(.caption.weight(.bold))
            if let score {
                Text(verbatim: "\(score)").font(.largeTitle.weight(.black)).monospacedDigit()
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.vertical, 12)
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            TeamArtView.card(look).opacity(0.75).background(Color(hex: look.surface))
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func details(away: Team, home: Team) -> some View {
        if let when = matchup.whenLabel(now: Date()) {
            fact("Kickoff", when)
        }
        switch history {
        case .loading:
            ProgressView().frame(minHeight: 60)
        case .failed:
            Button {
                Task { await load() }
            } label: {
                Text("Couldn’t load their season. Try again")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
        case .loaded(let history):
            if let game = history.lastMeeting, let score = score(game, away: away, home: home) {
                fact("\(game.weekTitle) in \(game.isHome ? away.city : home.city)", score)
            } else {
                fact(
                    "Regular season",
                    isProjected ? "Haven’t played each other" : "Didn’t play each other")
            }
            if isProjected {
                HStack(alignment: .top, spacing: DesignTokens.Spacing.md) {
                    remaining(away, history.awayRemaining)
                    remaining(home, history.homeRemaining)
                }
            }
        }
    }

    /// Winner first.
    private func score(_ game: ScheduleGame, away: Team, home: Team) -> String? {
        guard let own = game.teamScore, let other = game.opponentScore else { return nil }
        return own >= other
            ? "\(away.name) \(own), \(home.name) \(other)"
            : "\(home.name) \(other), \(away.name) \(own)"
    }

    private func fact(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: title).font(.caption.weight(.semibold))
                .foregroundStyle(chrome.mutedText)
            Text(verbatim: value).font(.callout.weight(.heavy))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(chrome.card, in: RoundedRectangle(cornerRadius: DesignTokens.Spacing.sm))
        .accessibilityElement(children: .combine)
    }

    private func remaining(_ team: Team, _ games: [ScheduleGame]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: "\(team.name) have left").font(.caption.weight(.semibold))
                .foregroundStyle(chrome.mutedText)
            if games.isEmpty {
                Text("No games").font(.subheadline.weight(.bold))
            }
            ForEach(games) { game in
                if let opponent = game.opponent {
                    let day = game.date.flatMap {
                        ScheduleKickoffFormatter.dateLabel(
                            date: $0, kickoffTime: nil, isPlayed: false)
                    }
                    Text(
                        verbatim: [day, game.opponentLine(for: opponent)].compactMap { $0 }
                            .joined(separator: " ")
                    )
                    .font(.subheadline.weight(.bold))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
