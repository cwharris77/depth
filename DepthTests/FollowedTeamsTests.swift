import Foundation
import Testing

@testable import Depth

@MainActor private func makeStore() -> (FollowedTeamsStore, UserPreferences) {
    let preferences = UserPreferences(
        defaults: UserDefaults(suiteName: "FollowedTeams-\(UUID().uuidString)") ?? .standard)
    return (FollowedTeamsStore(preferences: preferences), preferences)
}

private func team(_ id: String, _ conference: String, _ division: String) -> Team {
    Team(
        id: id, city: "", name: id, abbrev: "", conference: conference, division: division,
        colors: TeamColors(primary: "#002244", secondary: "#69BE28", accent: "#69BE28"),
        logo: nil, logoDark: nil)
}

@MainActor @Test func everyTeamIsInTheFeedUntilOneIsFollowed() {
    let (store, preferences) = makeStore()
    #expect(store.scope(favorite: "seahawks") == .all)
    store.toggle("rams", favorite: "seahawks")
    #expect(store.scope(favorite: "seahawks") == .teams(["rams", "seahawks"]))
    #expect(store.teamIds(favorite: "seahawks") == ["seahawks", "rams"])
    let relaunched = FollowedTeamsStore(preferences: preferences)
    #expect(relaunched.scope(favorite: "seahawks") == .teams(["rams", "seahawks"]))
    store.toggle("rams", favorite: "seahawks")
    #expect(store.scope(favorite: "seahawks") == .all, "back where it started")
}

@MainActor @Test func aFeedNarrowedByHandStaysNarrowedAfterUnfollowing() {
    let (store, _) = makeStore()
    store.toggle("rams", favorite: "seahawks")
    store.setShowsAll(true)
    store.setShowsAll(false)
    store.toggle("rams", favorite: "seahawks")
    #expect(store.scope(favorite: "seahawks") == .team("seahawks"))
}

@MainActor @Test func unfollowingSeveralTeamsRestoresAllTeams() {
    let (store, _) = makeStore()
    for id in ["rams", "49ers"] { store.toggle(id, favorite: "seahawks") }
    for id in ["rams", "49ers"] { store.toggle(id, favorite: "seahawks") }
    #expect(store.scope(favorite: "seahawks") == .all)

    store.toggle("rams", favorite: "seahawks")
    store.setShowsAll(true)
    store.toggle("49ers", favorite: "seahawks")
    for id in ["rams", "49ers"] { store.toggle(id, favorite: "seahawks") }
    #expect(store.scope(favorite: "seahawks") == .all)
}

@MainActor @Test func followingThenUnfollowingAcrossALaunchRestoresAllTeams() {
    let (store, preferences) = makeStore()
    store.toggle("rams", favorite: "seahawks")
    let relaunched = FollowedTeamsStore(preferences: preferences)
    relaunched.toggle("rams", favorite: "seahawks")
    #expect(relaunched.scope(favorite: "seahawks") == .all)
}

@MainActor @Test func allTeamsKeepsTheTeamsPicked() {
    let (store, _) = makeStore()
    store.toggle("rams", favorite: nil)
    store.setShowsAll(true)
    #expect(store.scope(favorite: nil) == .all)
    store.setShowsAll(false)
    #expect(store.scope(favorite: nil) == .team("rams"))
}

@MainActor @Test func unfollowingTheLastTeamShowsEveryoneForGood() {
    let (store, _) = makeStore()
    store.toggle("rams", favorite: nil)
    store.toggle("rams", favorite: nil)
    #expect(store.scope(favorite: nil) == .all)
    #expect(store.scope(favorite: "bills") == .all, "a favorite picked later doesn't narrow it")
}

@MainActor @Test func theSummaryNamesAWholeDivision() {
    let (store, _) = makeStore()
    let west = ["seahawks", "rams", "49ers", "cardinals"]
    let teams = west.map { team($0, "NFC", "West") } + [team("bills", "AFC", "East")]
    #expect(store.summary(favorite: "seahawks", teams: teams) == "All teams")
    for id in ["rams", "49ers"] { store.toggle(id, favorite: "seahawks") }
    #expect(store.summary(favorite: "seahawks", teams: teams) == "3 teams")
    store.toggle("cardinals", favorite: "seahawks")
    #expect(store.summary(favorite: "seahawks", teams: teams) == "NFC West")
    store.toggle("bills", favorite: "seahawks")
    #expect(store.summary(favorite: "seahawks", teams: teams) == "5 teams")
}

@MainActor @Test func aTeamTheLeagueDroppedIsUnfollowed() {
    let (store, preferences) = makeStore()
    store.toggle("gone", favorite: nil)
    store.setTier(.off, for: "gone")
    store.keep(only: [team("rams", "NFC", "West")], favorite: nil)
    #expect(store.picked.isEmpty && preferences.followedTeamIds.isEmpty)
    #expect(preferences.followedTeamTiers.isEmpty)
    #expect(store.scope(favorite: nil) == .all)
}

@MainActor @Test func aLevelIsKeptUntilTheTeamIsUnfollowed() {
    let (store, preferences) = makeStore()
    store.toggle("rams", favorite: "seahawks")
    #expect(store.pickedTiers(favorite: "seahawks") == ["rams": .bigMoments])
    store.setTier(.off, for: "rams")
    store.setTier(.everything, for: "bills")
    #expect(
        FollowedTeamsStore(preferences: preferences).pickedTiers(favorite: nil) == ["rams": .off])
    #expect(preferences.followedTeamTiers == ["rams": .off], "only a followed team has a level")
    store.toggle("rams", favorite: "seahawks")
    #expect(preferences.followedTeamTiers.isEmpty)
}

@MainActor @Test func theFavoriteIsNotAPick() {
    let (store, _) = makeStore()
    store.toggle("rams", favorite: nil)
    #expect(store.pickedTiers(favorite: "rams").isEmpty)
}

@Test func onlyTheSignInThatConfirmsTheAddressIsNew() {
    let confirmed = Date(timeIntervalSince1970: 1_000_000)
    #expect(DepthUser.isNew(confirmedAt: confirmed, lastSignInAt: confirmed + 0.2))
    #expect(!DepthUser.isNew(confirmedAt: confirmed, lastSignInAt: confirmed + 3600))
    #expect(!DepthUser.isNew(confirmedAt: nil, lastSignInAt: confirmed))
}
