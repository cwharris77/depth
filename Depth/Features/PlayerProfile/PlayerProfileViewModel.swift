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
    /// The player's headshot from each past stay, keyed by stint id.
    private(set) var photosByStint: [String: String] = [:]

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
            let claim = PlayerKnownForBuilder.claim(await highlights)
            let liveSeason = PlayerStatLedger.inProgressSeason(await schedule)
            let drafted = await draft
            guard requestID == latestRequestID else { return }
            draftLine = drafted
            teamsByAbbrev = Dictionary(
                (await teams ?? []).map { ($0.abbrev, $0) }, uniquingKeysWith: { first, _ in first }
            )
            knownFor = claim
            inProgressSeason = liveSeason
            let played = response.filter(\.hasPlayedGames)
            stats = played
            statsState = played.isEmpty ? .empty : .loaded
        } catch let error as DepthError {
            guard requestID == latestRequestID else { return }
            statsState = .failed(error)
        } catch {
            guard requestID == latestRequestID else { return }
            statsState = .failed(.server("\(error)"))
        }
    }

    // Draft records are keyed by current player id, so a historical profile has none to find.
    private func loadDraftLine() async -> String? {
        guard !isHistorical else { return nil }
        do {
            let pick = try await repository.draftPick(playerId: playerID)
            return PlayerProfileDisplay.draftLine(pick, experience: experience)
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

    /// Finds a headshot for each past stay from that team's roster for the stay's last
    /// season, then earlier seasons of the stay. A season without one is skipped, so the
    /// card keeps the player's current photo when none is found.
    func loadStintPhotos(
        stints: [PlayerTeamStint], playerName: String, teamsByAbbrev: [String: Team]
    ) async {
        var found: [String: String] = [:]
        for stint in stints {
            guard let team = teamsByAbbrev[stint.teamAbbrev] else { continue }
            for year in stride(from: stint.lastSeason, through: stint.firstSeason, by: -1) {
                guard
                    let snapshot = try? await repository.teamSeason(teamId: team.id, season: year),
                    let url = snapshot.players.first(where: {
                        PlayerNameKey.key($0.name) == PlayerNameKey.key(playerName)
                            && $0.photoUrl != nil
                    })?.photoUrl
                else { continue }
                found[stint.id] = url
                break
            }
        }
        photosByStint = found
    }

    func retry() async {
        await load()
    }
}
