import Foundation
import Testing

/// A clock that only moves when the test calls `advance(by:expectingSleepers:)`, so delays are checked without
/// waiting for real time.
///
/// Nothing here counts yields. A task reaches its sleep only once its executor runs it, which under load can be
/// after the test moved on, so `advance` first waits until the sleepers the test expects are registered. A woken
/// task then finishes on its own executor, so tests wait for its effect with `waitUntil(_:)` before checking it.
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

    func sleep(until deadline: Instant, tolerance _: Duration?) async throws {
        let id = UUID()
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

    /// Waits until at least `expectedSleepers` tasks are asleep on the clock, moves time forward, then wakes every
    /// sleeper whose deadline passed, earliest first.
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
            }
            return due.values.sorted { $0.deadline < $1.deadline }
        }
        for sleeper in due {
            sleeper.continuation.resume()
        }
    }

    private func waitForSleepers(_ count: Int, sourceLocation: SourceLocation) async {
        let deadline = ContinuousClock.now + TestWait.timeout
        while sleeperCount < count {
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
}

enum TestWait {
    /// Long enough for a loaded simulator; a correct test finishes far sooner.
    static let timeout = Duration.seconds(10)
    static let pollInterval = Duration.milliseconds(1)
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
