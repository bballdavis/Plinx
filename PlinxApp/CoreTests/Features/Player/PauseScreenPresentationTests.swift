import Foundation
@testable import Plinx
import Testing

@MainActor
struct PauseScreenPresentationTests {
    private let delay = Duration.milliseconds(100)
    private let clock = TestClock()

    private func makePresentation() -> PauseScreenPresentation {
        PauseScreenPresentation(delay: delay, clock: clock)
    }

    /// Moves past the delay once `countdowns` countdowns are asleep on the clock; a cancelled one never sleeps.
    private func waitPastDelay(countdowns: Int) async {
        await clock.advance(by: delay * 3, expectingSleepers: countdowns)
    }

    @Test func `staying eligible for the delay presents the pause screen`() async {
        let presentation = makePresentation()

        presentation.update(isEligible: true)
        #expect(!presentation.isPresented)

        await waitPastDelay(countdowns: 1)
        await waitUntil { presentation.isPresented }
        #expect(presentation.isPresented)
    }

    @Test func `losing eligibility before the delay never presents`() async {
        let presentation = makePresentation()

        presentation.update(isEligible: true)
        presentation.update(isEligible: false)

        await waitPastDelay(countdowns: 0)
        #expect(!presentation.isPresented)
    }

    @Test func `losing eligibility while presented dismisses`() async {
        let presentation = makePresentation()
        presentation.update(isEligible: true)
        await waitPastDelay(countdowns: 1)
        await waitUntil { presentation.isPresented }

        presentation.update(isEligible: false)

        #expect(!presentation.isPresented)
    }

    @Test func `an interaction dismisses and presents again after another delay`() async {
        let presentation = makePresentation()
        presentation.update(isEligible: true)
        await waitPastDelay(countdowns: 1)
        await waitUntil { presentation.isPresented }

        #expect(presentation.registerInteraction())
        #expect(!presentation.isPresented)

        await waitPastDelay(countdowns: 1)
        await waitUntil { presentation.isPresented }
        #expect(presentation.isPresented)
    }

    @Test func `an interaction before the delay restarts the countdown`() async {
        let presentation = makePresentation()
        presentation.update(isEligible: true)

        await clock.advance(by: delay / 2, expectingSleepers: 1)
        #expect(!presentation.registerInteraction())
        // The first countdown is cancelled; only the restarted one sleeps, due half a delay from now.
        await clock.advance(by: delay / 2, expectingSleepers: 1)
        #expect(!presentation.isPresented)

        await waitPastDelay(countdowns: 1)
        await waitUntil { presentation.isPresented }
        #expect(presentation.isPresented)
    }

    @Test func `an interaction while ineligible starts nothing`() async {
        let presentation = makePresentation()

        #expect(!presentation.registerInteraction())

        await waitPastDelay(countdowns: 0)
        #expect(!presentation.isPresented)
    }

    @Test func `cancelling dismisses and stops the countdown`() async {
        let presentation = makePresentation()
        presentation.update(isEligible: true)

        presentation.cancel()

        await waitPastDelay(countdowns: 0)
        #expect(!presentation.isPresented)
    }
}
