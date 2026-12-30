import Foundation
import Testing

@testable import Depth

private let field = FieldUnderTabBar(
    markings: FieldMarkings(yardScale: FieldYardScale(pointsPerUnit: 10, originY: 0), paint: nil),
    height: 500)

@MainActor
@Test func aFieldViewWithNothingToPublishLeavesAnotherViewsField() {
    let store = CurrentTeamStore()
    let shown = UUID()
    let hidden = UUID()

    store.publishField(field, from: shown)
    store.publishField(nil, from: hidden)
    store.withdrawField(from: hidden)

    #expect(store.fieldUnderTabBar == field)
}

@MainActor
@Test func aFieldViewWithdrawsItsOwnField() {
    let store = CurrentTeamStore()
    let owner = UUID()

    store.publishField(field, from: owner)
    store.publishField(nil, from: owner)

    #expect(store.fieldUnderTabBar == nil)
}

@MainActor
@Test func aLaterPublisherKeepsItsFieldWhenTheEarlierOneWithdraws() {
    let store = CurrentTeamStore()
    let earlier = UUID()

    store.publishField(field, from: earlier)
    store.publishField(field, from: UUID())
    store.withdrawField(from: earlier)

    #expect(store.fieldUnderTabBar == field)
}
