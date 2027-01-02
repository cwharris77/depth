import Foundation
import Observation

/// Whose news the feed opens on, kept on this device: every team, or the favorite and the
/// teams picked beside it. Each picked team has its own notification level, which it keeps
/// until it is unfollowed.
@Observable
@MainActor
final class FollowedTeamsStore {
    /// How many teams it takes before All teams is suggested.
    static let manyTeams = 10

    /// The teams picked beside the favorite, oldest first. Kept while `showsAll` is on.
    private(set) var picked: [String]
    /// The levels that aren't Big moments, by picked team.
    private var tiers: [String: NotificationTier]
    private var showsAll: Bool
    /// Whether the followed teams' feed also tells the league's biggest news.
    private(set) var highlights: Bool
    /// Whether the feed is the followed teams unless All teams is turned on, and so empty
    /// with none followed. Otherwise it is every team until one is picked.
    let followsByDefault: Bool
    private let preferences: UserPreferences

    init(preferences: UserPreferences, followsByDefault: Bool = false) {
        self.preferences = preferences
        self.followsByDefault = followsByDefault
        highlights = preferences.feedLeagueHighlights
        picked = preferences.followedTeamIds
        tiers = preferences.followedTeamTiers
        if followsByDefault {
            // The older value was also turned on by following nobody, so on its own it is a
            // choice only beside followed teams.
            let followsAny =
                !preferences.followedTeamIds.isEmpty || preferences.favoriteTeamId != nil
            showsAll =
                preferences.feedAllTeamsChoice
                ?? (preferences.feedShowsAllTeamsChoice == true && followsAny)
        } else {
            showsAll = preferences.feedShowsAllTeams
        }
    }

    /// The favorite, which is always followed, then the picked teams.
    func teamIds(favorite: String?) -> [String] {
        guard let favorite else { return picked }
        return [favorite] + picked.filter { $0 != favorite }
    }

    /// The notification level of each team picked beside the favorite.
    func pickedTiers(favorite: String?) -> [String: NotificationTier] {
        Dictionary(
            uniqueKeysWithValues: Set(picked).subtracting([favorite].compactMap { $0 })
                .map { ($0, tiers[$0] ?? .bigMoments) })
    }

    /// Does nothing for a team that isn't picked.
    func setTier(_ tier: NotificationTier, for teamId: String) {
        guard picked.contains(teamId) else { return }
        tiers[teamId] = tier == .bigMoments ? nil : tier
        preferences.followedTeamTiers = tiers
    }

    func showsAll(favorite: String?) -> Bool {
        showsAll || (!followsByDefault && teamIds(favorite: favorite).isEmpty)
    }

    func scope(favorite: String?) -> FeedScope {
        let ids = teamIds(favorite: favorite)
        if showsAll(favorite: favorite) { return .all }
        return ids.count == 1 ? .team(ids[0]) : .teams(ids.sorted())
    }

    /// The followed home scope is pending while the account can still supply its only team.
    func scope(favorite: String?, favoriteIsUnresolved: Bool) -> FeedScope? {
        let scope = scope(favorite: favorite)
        return favoriteIsUnresolved && scope == .teams([]) ? nil : scope
    }

    /// "All teams", a division when it is exactly that, or a count.
    func summary(favorite: String?, teams: [Team]) -> String {
        let ids = Set(teamIds(favorite: favorite))
        if showsAll(favorite: favorite) { return "All teams" }
        if let one = teams.first(where: { ids.contains($0.id) }) {
            let division = teams.filter {
                $0.conference == one.conference && $0.division == one.division
            }
            if Set(division.map(\.id)) == ids, ids.count > 1 {
                return "\(one.conference) \(one.division)"
            }
        }
        if ids.isEmpty { return "No teams" }
        return ids.count == 1 ? "1 team" : "\(ids.count) teams"
    }

    /// Following a team narrows the feed to the teams followed.
    func toggle(_ teamId: String, favorite: String?) {
        if let index = picked.firstIndex(of: teamId) {
            picked.remove(at: index)
            forgetUnpickedTiers()
            restoreAllTeams(favorite: favorite)
        } else {
            // Read before narrowing, which forgets that an earlier follow did it.
            let narrowsFromAll =
                showsAll(favorite: favorite) || preferences.feedFollowNarrowedAllTeams
            picked.append(teamId)
            setShowsAll(false)
            if narrowsFromAll { preferences.feedFollowNarrowedAllTeams = true }
        }
        preferences.followedTeamIds = picked
    }

    /// Drops teams the league no longer lists, which have no card to unfollow them on.
    func keep(only teams: [Team], favorite: String?) {
        let known = Set(teams.map(\.id))
        guard !picked.allSatisfy(known.contains) else { return }
        picked.removeAll { !known.contains($0) }
        forgetUnpickedTiers()
        preferences.followedTeamIds = picked
        restoreAllTeams(favorite: favorite)
    }

    /// Returns to All teams when nothing is left to show, or when the follows being undone
    /// are what narrowed the feed away from it.
    private func restoreAllTeams(favorite: String?) {
        guard !followsByDefault, picked.isEmpty else { return }
        if favorite == nil || preferences.feedFollowNarrowedAllTeams { setShowsAll(true) }
    }

    private func forgetUnpickedTiers() {
        tiers = tiers.filter { picked.contains($0.key) }
        preferences.followedTeamTiers = tiers
    }

    func setHighlights(_ on: Bool) {
        highlights = on
        preferences.feedLeagueHighlights = on
    }

    func setShowsAll(_ on: Bool) {
        showsAll = on
        preferences.feedShowsAllTeams = on
        preferences.feedFollowNarrowedAllTeams = false
        if followsByDefault { preferences.feedAllTeamsChoice = on }
    }
}
