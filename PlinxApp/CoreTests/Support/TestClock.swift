import Foundation
import Testing

/// A clock that only moves when the test calls `advance(by:expectingSleepers:)`, so delays are checked without
/// waiting for real time.
///
/// Nothing here counts yields. A task reaches its sleep only once its executor runs it, which under load can be
/// after the test moved on, so `advance` first waits until exactly the sleepers the test expects are registered: a
/// leaked or extra sleeper fails the test instead of passing it. `advance` returns once every task it woke has left
/// its sleep. A woken task then finishes on its own executor, so tests wait for its effect with `waitUntil(_:)`, and
/// a test that expects nothing to happen calls `settle()` before checking.
///
/// A negative test (a cancelled countdown never fires) first waits for the countdown to be asleep, then cancels and
/// waits for the clock to have no sleeper (`waitUntil { clock.sleeperCount == 0 }`): a countdown that is not cancelled
/// stays asleep and fails the wait, however late its task started.
final nonisolated class TestClock: Clock, @unchecked Sendable {
    struct Instant: InstantProtocol {
        var offset: Duration

        func advanced(by duration: Duration) -> Instant {
            Instant(offset: offset + duration)
        }

        func duration(to other: Instant) -> Duration {
            other.offset - offset
        }

        static func < (lhs: Instant, rhs: Instant) -> Bool {
            lhs.offset < rhs.offset
        }
    }

    private struct Sleeper {
        let deadline: Instant
        let continuation: CheckedContinuation<Void, Error>
    }

    private let lock = NSLock()
    private var current = Instant(offset: .zero)
    private var sleepers: [UUID: Sleeper] = [:]
    private var cancelled: Set<UUID> = []
    /// Sleepers `advance` woke that have not left `sleep` yet.
    private var waking: Set<UUID> = []

    var now: Instant {
        lock.withLock { current }
    }

    var minimumResolution: Duration {
        .zero
    }

    /// The number of tasks asleep on this clock.
    var sleeperCount: Int {
        lock.withLock { sleepers.count }
    }

    /// When each sleeping task is due, earliest first. A restarted countdown shows here as one deadline a whole delay
    /// from the restart; a leaked one shows as a second, earlier deadline.
    var sleeperDeadlines: [Instant] {
        lock.withLock { sleepers.values.map(\.deadline).sorted() }
    }

    func sleep(until deadline: Instant, tolerance _: Duration?) async throws {
        let id = UUID()
        defer {
            lock.withLock { _ = waking.remove(id) }
        }
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                let outcome: Result<Void, Error>? = lock.withLock {
                    // The cancellation handler can run before the sleeper is registered.
                    if cancelled.remove(id) != nil {
                        return .failure(CancellationError())
                    }
                    if deadline <= current {
                        return .success(())
                    }
                    sleepers[id] = Sleeper(deadline: deadline, continuation: continuation)
                    return nil
                }
                if let outcome {
                    continuation.resume(with: outcome)
                }
            }
        } onCancel: {
            let sleeper = lock.withLock {
                guard let sleeper = sleepers.removeValue(forKey: id) else {
                    cancelled.insert(id)
                    return Sleeper?.none
                }
                return sleeper
            }
            sleeper?.continuation.resume(throwing: CancellationError())
        }
    }

    /// Waits until exactly `expectedSleepers` tasks are asleep on the clock, moves time forward, wakes every sleeper
    /// whose deadline passed, earliest first, and waits until each woken task has left its sleep.
    ///
    /// Pass the number of tasks the test started that should be sleeping now; a cancelled task never counts. A task
    /// that registered after time moved would compute its deadline from the new time and sleep past the one the
    /// test meant.
    func advance(
        by duration: Duration,
        expectingSleepers expectedSleepers: Int,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) async {
        await waitForSleepers(expectedSleepers, sourceLocation: sourceLocation)
        let due = lock.withLock {
            current = current.advanced(by: duration)
            let due = sleepers.filter { $0.value.deadline <= current }
            for id in due.keys {
                sleepers[id] = nil
                waking.insert(id)
            }
            return due.values.sorted { $0.deadline < $1.deadline }
        }
        for sleeper in due {
            sleeper.continuation.resume()
        }
        await waitUntilWoken(sourceLocation: sourceLocation)
    }

    /// Waits until exactly `count` tasks are asleep on the clock.
    func waitForSleepers(_ count: Int, sourceLocation: SourceLocation = #_sourceLocation) async {
        let deadline = ContinuousClock.now + TestWait.timeout
        while sleeperCount != count {
            guard ContinuousClock.now < deadline else {
                Issue.record(
                    "Expected \(count) task(s) asleep on the test clock, found \(sleeperCount)",
                    sourceLocation: sourceLocation,
                )
                return
            }
            try? await Task.sleep(for: TestWait.pollInterval)
        }
    }

    private func waitUntilWoken(sourceLocation: SourceLocation) async {
        let deadline = ContinuousClock.now + TestWait.timeout
        while lock.withLock({ !waking.isEmpty }) {
            guard ContinuousClock.now < deadline else {
                Issue.record("A task the test clock woke never left its sleep", sourceLocation: sourceLocation)
                return
            }
            try? await Task.sleep(for: TestWait.pollInterval)
        }
    }

    /// Lets tasks the clock woke, or tasks that have not started yet, run what they do next on the main actor, so a
    /// check that nothing happened is not made before they could act. A correct test never depends on it to pass.
    @MainActor
    func settle() async {
        for _ in 0 ..< TestWait.settlePauses {
            try? await Task.sleep(for: TestWait.pollInterval)
            await Task.yield()
        }
    }
}

enum TestWait {
    /// Long enough for a loaded simulator; a correct test finishes far sooner.
    static let timeout = Duration.seconds(10)
    static let pollInterval = Duration.milliseconds(1)
    /// Short real-time pauses `TestClock.settle()` gives other tasks.
    static let settlePauses = 20
}

/// Waits until `condition` holds, checking it on the main actor between short real-time pauses, and records a
/// failure if it still does not hold after `TestWait.timeout`. Use it to check the effect of a task the test clock
/// woke, which runs on its own executor.
@MainActor
func waitUntil(
    sourceLocation: SourceLocation = #_sourceLocation,
    _ condition: @MainActor () -> Bool,
) async {
    let deadline = ContinuousClock.now + TestWait.timeout
    while !condition() {
        guard ContinuousClock.now < deadline else {
            Issue.record("Timed out waiting for the condition", sourceLocation: sourceLocation)
            return
        }
        try? await Task.sleep(for: TestWait.pollInterval)
    }
}
