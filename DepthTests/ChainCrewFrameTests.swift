import Foundation
import Testing

@testable import Depth

@Suite struct ChainCrewFrameTests {
    private let offscreen: CGFloat = 280

    private func frame(_ elapsed: TimeInterval) -> ChainCrewFrame {
        ChainCrewFrame(elapsed: elapsed, offscreenX: offscreen)
    }

    private var loopTimes: [TimeInterval] {
        stride(from: 0, through: ChainCrewFrame.cycleDuration, by: 0.01).map {
            ChainCrewFrame.morphDuration + $0
        }
    }

    @Test func aStallPausesTheClockInsteadOfSkippingAhead() {
        let clock = ChainCrewClock()
        let start = Date(timeIntervalSinceReferenceDate: 0)

        #expect(clock.elapsed(at: start) == 0)
        #expect(clock.elapsed(at: start + 1) == ChainCrewClock.maxStep)
        #expect(abs(clock.elapsed(at: start + 1.01) - ChainCrewClock.maxStep - 0.01) < 0.000001)
    }

    @Test func startsExactlyOnTheLaunchMark() {
        let start = frame(0)
        let markScale: CGFloat = 180.0 / 1024.0

        #expect(start.rear.x == (270 - 512) * markScale)
        #expect(start.scale == markScale)
        #expect(start.barsOpacity == 1)
        #expect(start.sceneOpacity == 0)
        #expect(start.front.x == offscreen)
    }

    @Test func morphEndsWithATautChainAndNoBars() {
        let ready = frame(ChainCrewFrame.morphDuration)

        #expect(ready.rear.x == -110)
        #expect(ready.front.x == 110)
        #expect(ready.barsOpacity == 0)
        #expect(ready.sceneOpacity == 1)
    }

    @Test func chainIsVisibleEarlyInTheMorph() {
        #expect(frame(0.25).chainOpacity > 0)
        #expect(frame(ChainCrewFrame.morphDuration).chainOpacity == 1)
    }

    @Test func sticksNearlyTouchButNeverCross() {
        let gaps = loopTimes.map { frame($0).front.x - frame($0).rear.x }

        #expect(abs((gaps.min() ?? 0) - 60) < 0.5)
        #expect(abs((gaps.max() ?? 0) - 220) < 0.5)
    }

    @Test func theLoopRepeatsWithoutAJump() {
        let first = frame(ChainCrewFrame.morphDuration)
        let last = frame(ChainCrewFrame.morphDuration + ChainCrewFrame.cycleDuration - 0.0001)

        #expect(abs(first.rear.x - last.rear.x) < 0.1)
        #expect(abs(first.front.x - last.front.x) < 0.1)
        let drift = abs(first.groundOffset - last.groundOffset)
        #expect(min(drift, ChainCrewFrame.groundPeriod - drift) < 0.1)
    }

    @Test func aPlantedStickStaysFixedToTheGround() {
        let early = frame(ChainCrewFrame.morphDuration + 0.2)
        let later = frame(ChainCrewFrame.morphDuration + 0.5)

        // Both samples fall while only the rear stick walks.
        #expect(
            abs((later.front.x - early.front.x) + (later.groundOffset - early.groundOffset)) < 0.001
        )
    }

    @Test func chainNeverSinksBelowTheGround() {
        let lowest = loopTimes.flatMap { time in
            let chain = frame(time).chain
            return stride(from: 0.0, through: 1.0, by: 0.05).map { u in
                let v = 1 - u
                let ends = v * v * v * chain.start.y + u * u * u * chain.end.y
                let controls = 3 * v * v * u * chain.control1.y + 3 * v * u * u * chain.control2.y
                return CGFloat(ends + controls)
            }
        }.max()

        // y grows downward and the ground is zero.
        #expect((lowest ?? 1) <= 0)
    }
}
