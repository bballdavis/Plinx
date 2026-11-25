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

    /// Moves past the delay once `countdowns` countdowns, and no more, are asleep on the clock; a cancelled one never
    /// sleeps.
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

    /// Waits for the countdown to be asleep on the clock, so a test can then check that cancelling it removes it.
    private func waitForCountdown() async {
        await clock.waitForSleepers(1)
    }

    /// Moves past the delay with no countdown left, then gives any task that could still act a chance to.
    private func waitPastDelayWithNoCountdown() async {
        await clock.advance(by: delay * 3, expectingSleepers: 0)
        await clock.settle()
    }

    @Test func `losing eligibility before the delay never presents`() async {
        let presentation = makePresentation()

        presentation.update(isEligible: true)
        await waitForCountdown()
        presentation.update(isEligible: false)

        // A countdown that is not cancelled stays asleep and fails this wait.
        await waitUntil { clock.sleeperCount == 0 }
        await waitPastDelayWithNoCountdown()
        #expect(!presentation.isPresented)
    }

    @Test func `losing eligibility before the countdown starts never presents`() async {
        let presentation = makePresentation()

        presentation.update(isEligible: true)
        presentation.update(isEligible: false)

        // The cancelled countdown task may start after this point; it must never fall asleep on the clock.
        await clock.settle()
        #expect(clock.sleeperCount == 0)
        await waitPastDelayWithNoCountdown()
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
        // The first countdown is cancelled; only the restarted one sleeps, due a whole delay from now. A first
        // countdown left running would show here as a second, earlier deadline.
        let restartedDeadline = clock.now.advanced(by: delay)
        await waitUntil { clock.sleeperDeadlines == [restartedDeadline] }
        await clock.advance(by: delay / 2, expectingSleepers: 1)
        await clock.settle()
        #expect(!presentation.isPresented)

        await waitPastDelay(countdowns: 1)
        await waitUntil { presentation.isPresented }
        #expect(presentation.isPresented)
    }

    @Test func `an interaction while ineligible starts nothing`() async {
        let presentation = makePresentation()

        #expect(!presentation.registerInteraction())

        await clock.settle()
        #expect(clock.sleeperCount == 0, "No countdown starts while ineligible")
        await waitPastDelayWithNoCountdown()
        #expect(!presentation.isPresented)
    }

    @Test func `cancelling dismisses and stops the countdown`() async {
        let presentation = makePresentation()
        presentation.update(isEligible: true)
        await waitForCountdown()

        presentation.cancel()

        await waitUntil { clock.sleeperCount == 0 }
        await waitPastDelayWithNoCountdown()
        #expect(!presentation.isPresented)
    }
}
