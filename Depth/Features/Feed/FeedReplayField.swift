import SwiftUI

/// One field at the top of the feed that plays lineup changes, a team at a time.
struct FeedReplayField: View {
    /// What is playing. A new `run` plays the same change again.
    private struct Cue: Hashable {
        var step: FeedReplay.Step
        var run = 0
    }

    private static let fieldHeight: CGFloat = 300
    private static let height: CGFloat = 200

    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    let model: FeedTabModel
    let onSelect: (TeamEvent) -> Void

    /// Nil until the reader picks a team or a change plays through.
    @State private var picked: Cue?
    @State private var settled: Cue?

    var body: some View {
        let replay = model.replay
        // The list says the same in words, which is all that fits at the largest sizes.
        if !dynamicTypeSize.isAccessibilitySize, let cue = cue(in: replay),
            let team = replay.team(cue.step.teamId)
        {
            let event = team.changes[cue.step.index]
            VStack(alignment: .leading, spacing: 0) {
                if replay.teams.count > 1 { strip(replay, shown: team.id) }
                field(event, cue: cue)
                caption(event, team: team, cue: cue, next: replay.step(after: cue.step))
            }
            .task(id: team.id) { await model.loadFieldRoster(team.id) }
            .task(id: Playback(cue: cue, isReady: model.rosters[team.id] != nil)) {
                await play(cue, in: team)
            }
        }
    }

    private struct Playback: Hashable {
        let cue: Cue
        let isReady: Bool
    }

    /// The picked change, or the first one when nothing is picked or a refresh dropped it.
    private func cue(in replay: FeedReplay) -> Cue? {
        if let picked, let team = replay.team(picked.step.teamId),
            team.changes.indices.contains(picked.step.index)
        {
            return picked
        }
        return replay.teams.first.map { Cue(step: .init(teamId: $0.id, index: 0)) }
    }

    /// Plays one change, then moves on to the team's next. The next team waits to be asked for.
    private func play(_ cue: Cue, in team: FeedReplay.Team) async {
        guard model.rosters[team.id] != nil, settled != cue else { return }
        guard (try? await Task.sleep(for: .milliseconds(350))) != nil else { return }
        withAnimation(reduceMotion ? nil : DesignTokens.Motion.formation) { settled = cue }
        guard !reduceMotion, !voiceOver, cue.step.index + 1 < team.changes.count,
            (try? await Task.sleep(for: .seconds(2.5))) != nil
        else { return }
        picked = Cue(
            step: .init(teamId: team.id, index: cue.step.index + 1), run: cue.run)
    }

    private func pick(_ step: FeedReplay.Step, after cue: Cue) {
        picked = Cue(step: step, run: cue.run + 1)
    }

    // MARK: - Teams

    private func strip(_ replay: FeedReplay, shown: String) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    ForEach(replay.teams) { team in
                        if let info = model.teams[team.id] {
                            badge(info, isNew: team.isNew, isShown: team.id == shown).id(team.id)
                        }
                    }
                }
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            }
            .scrollIndicators(.hidden)
            .onChange(of: shown) { _, id in withAnimation { proxy.scrollTo(id) } }
        }
        .padding(.vertical, DesignTokens.Spacing.sm)
    }

    private func badge(_ team: Team, isNew: Bool, isShown: Bool) -> some View {
        Button {
            picked = Cue(step: .init(teamId: team.id, index: 0), run: (picked?.run ?? 0) + 1)
        } label: {
            TeamBadge(team: team)
                .opacity(isShown ? 1 : 0.6)
                .padding(DesignTokens.Spacing.xs)
                .overlay { if isShown { Circle().strokeBorder(.white, lineWidth: 2) } }
                .overlay(alignment: .topTrailing) {
                    if isNew {
                        Circle().fill(chrome.mark).frame(width: 10, height: 10)
                    }
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            [
                team.name, team.id == model.favoriteId ? "your team" : nil,
                isNew ? "new lineup changes" : "lineup changes",
            ].compactMap { $0 }.joined(separator: ", ")
        )
        .accessibilityAddTraits(isShown ? .isSelected : [])
        .accessibilityIdentifier("feed-replay-team-\(team.id)")
    }

    // MARK: - Field

    private func field(_ event: TeamEvent, cue: Cue) -> some View {
        GeometryReader { proxy in
            if let snapshot = model.rosters[event.teamId] {
                let lineup = FeedLineup.make(event: event, snapshot: snapshot)
                DepthChartFieldView(
                    snapshot: snapshot, unit: lineup?.unit ?? unit(of: event),
                    formation: lineup?.formation, nameMode: .inlineOnly,
                    spotlight: lineup.map {
                        FieldSpotlight(
                            slotKey: $0.slotKey, incomingName: $0.incomingName,
                            outgoingLabel: $0.outgoingLabel,
                            isSettled: settled == cue || reduceMotion)
                    },
                    onSelectPlayer: { _ in }
                )
                .frame(height: Self.fieldHeight)
                .offset(y: -top(lineup, snapshot: snapshot, width: proxy.size.width))
                // Each change starts from the lineup before it, not from the last one's end.
                .id(cue)
            } else {
                Color.white.opacity(0.04)
            }
        }
        .frame(height: Self.height)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func unit(of event: TeamEvent) -> Unit {
        event.payload.position.flatMap(Position.init(chartKey:))?.unit ?? .offense
    }

    /// Where the visible part of the field starts. The player who left stands behind his own
    /// side of the ball, so the spot sits high on offense and low on defense.
    private func top(_ lineup: FeedLineup?, snapshot: TeamSnapshot, width: CGFloat) -> CGFloat {
        guard let lineup else { return 0 }
        let spot = DepthChartFieldView.spotCenterY(
            lineup.slotKey, snapshot: snapshot, unit: lineup.unit, formation: lineup.formation,
            size: CGSize(width: width, height: Self.fieldHeight))
        let share = lineup.unit == .offense ? 0.3 : 0.68
        return min(max(spot - Self.height * share, 0), Self.fieldHeight - Self.height)
    }

    // MARK: - Caption

    private func caption(
        _ event: TeamEvent, team: FeedReplay.Team, cue: Cue, next: FeedReplay.Step?
    ) -> some View {
        let name = model.teams[team.id]?.name
        let facts = [
            team.id == model.favoriteId ? "Your team" : name,
            team.changes.count > 1 ? "\(cue.step.index + 1) of \(team.changes.count)" : nil,
        ].compactMap { $0 }
        return HStack(spacing: 0) {
            Button {
                onSelect(event)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(FeedLine(event, teamName: name).text)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        // Room for two lines, so the list below holds still between changes.
                        .lineLimit(2, reservesSpace: true)
                    Text(facts.joined(separator: " · "))
                        .font(.footnote).foregroundStyle(chrome.mutedText)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("feed-replay-caption")
            control("Replay", icon: "arrow.counterclockwise") {
                pick(.init(teamId: team.id, index: 0), after: cue)
            }
            control("Next change", icon: "forward.end.fill") {
                if let next { pick(next, after: cue) }
            }
            .disabled(next == nil)
            .opacity(next == nil ? 0.35 : 1)
        }
        .padding(.leading, DesignTokens.Spacing.screenMargin)
        .padding(.trailing, DesignTokens.Spacing.sm)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderStrong).frame(height: 1)
        }
    }

    private func control(_ label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.body.weight(.semibold))
                .foregroundStyle(chrome.mark)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(
            "feed-replay-\(label == "Replay" ? "again" : "next")")
    }
}
