import Foundation
import Observation

// Feature-local state for the profile's lazy stats and highlights reads. A monotonically increasing
// request id makes a late response from retry, dismissal, or a replaced sheet inert,
// so it can never overwrite the currently visible profile.
@Observable
@MainActor
final class PlayerProfileViewModel {
    enum StatsState: Equatable {
        case loading
        case loaded
        case empty
        case failed(DepthError)
    }

    let playerID: String
    let teamID: String?
    private(set) var statsState: StatsState = .loading
    private(set) var stats: [PlayerSeasonStats] = []
    /// The profile's lead claim, from the player's highlight file. Nil while loading, when
    /// the file is missing, or when no career high is rare enough to claim.
    private(set) var knownFor: PlayerKnownForClaim?
    /// The season still being played, from the profile team's schedule. Nil without a team,
    /// when the schedule read fails, or once the regular season is played out.
    private(set) var inProgressSeason: Int?
    /// Nil while loading, when the read fails, or when there is nothing to claim.
    private(set) var draftLine: String?
    /// Every team keyed by abbreviation, so a past stay's card finds its colors and crest.
    /// Empty until loaded or when the read fails; cards then fall back to the abbreviation.
    private(set) var teamsByAbbrev: [String: Team] = [:]
    /// The player's place on each season's roster, for the past cards' photos and numbers.
    /// Empty until loaded or when the read fails; those cards then show initials.
    private(set) var rosterSeasons: [PlayerRosterSeason] = []
    /// The pick behind `draftLine`.
    private(set) var draftPick: DraftPick?

    private let experience: Int?
    private let isHistorical: Bool
    private let repository: DepthRepository
    private var latestRequestID = 0

    init(
        playerID: String, teamID: String?, repository: DepthRepository, experience: Int? = nil,
        isHistorical: Bool = false
    ) {
        self.experience = experience
        self.isHistorical = isHistorical
        self.playerID = playerID
        self.teamID = teamID
        self.repository = repository
    }

    func load() async {
        latestRequestID += 1
        let requestID = latestRequestID
        statsState = .loading
        async let highlights = try? repository.playerHighlights(
            playerId: playerID, teamId: teamID)
        async let schedule = scheduleForInProgressSeason()
        async let draft = loadDraftLine()
        let wantsTeams = DepthEnvironment.featureFlags.isEnabled(.uniformLook)
        async let teams = wantsTeams ? try? repository.teams() : nil
        do {
            let response = try await repository.playerStats(playerId: playerID, teamId: teamID)
            let teamList = await teams ?? []
            guard requestID == latestRequestID else { return }
            // The card and the ledger need only these two; the rest fills in behind them.
            teamsByAbbrev = Dictionary(
                teamList.map { ($0.abbrev, $0) }, uniquingKeysWith: { first, _ in first })
            let played = response.filter(\.hasPlayedGames)
            stats = played
            statsState = played.isEmpty ? .empty : .loaded
            let claim = PlayerKnownForBuilder.claim(await highlights)
            let liveSeason = PlayerStatLedger.inProgressSeason(await schedule)
            let drafted = await draft
            guard requestID == latestRequestID else { return }
            draftLine = drafted?.line
            draftPick = drafted?.pick
            knownFor = claim
            inProgressSeason = liveSeason
        } catch let error as DepthError {
            guard requestID == latestRequestID else { return }
            statsState = .failed(error)
        } catch {
            guard requestID == latestRequestID else { return }
            statsState = .failed(.server("\(error)"))
        }
    }

    // Draft records are keyed by current player id, so a historical profile has none to find.
    private func loadDraftLine() async -> (line: String?, pick: DraftPick?)? {
        guard !isHistorical else { return nil }
        do {
            let pick = try await repository.draftPick(playerId: playerID)
            return (PlayerProfileDisplay.draftLine(pick, experience: experience), pick)
        } catch {
            return nil
        }
    }

    // The team's current schedule decides whether its newest season is still running. A
    // failed read only drops the in-progress treatment, so it never fails the stats load.
    private func scheduleForInProgressSeason() async -> TeamSchedule? {
        guard let teamID else { return nil }
        return try? await repository.teamSchedule(teamId: teamID, season: nil)
    }

    func loadRosterSeasons(playerName: String) async {
        rosterSeasons =
            (try? await repository.playerRosterSeasons(playerId: playerID, name: playerName)) ?? []
    }

    func retry() async {
        await load()
    }
}
