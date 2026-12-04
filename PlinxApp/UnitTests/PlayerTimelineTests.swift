@testable import Plinx
import XCTest

final class PlayerTimelineTests: XCTestCase {
    func test_validDurationRejectsMissingZeroNegativeAndNonFiniteValues() {
        XCTAssertNil(PlayerTimelinePolicy.validDuration(nil))
        XCTAssertNil(PlayerTimelinePolicy.validDuration(0))
        XCTAssertNil(PlayerTimelinePolicy.validDuration(-1))
        XCTAssertNil(PlayerTimelinePolicy.validDuration(.infinity))
        XCTAssertNil(PlayerTimelinePolicy.validDuration(.nan))
        XCTAssertEqual(PlayerTimelinePolicy.validDuration(90), 90)
    }

    func test_positionAndBufferValuesAreSanitizedBeforeRendering() {
        XCTAssertEqual(PlayerTimelinePolicy.clampedPosition(-4, duration: 100), 0)
        XCTAssertEqual(PlayerTimelinePolicy.clampedPosition(120, duration: 100), 100)
        XCTAssertEqual(PlayerTimelinePolicy.clampedPosition(.infinity, duration: 100), 0)
        XCTAssertEqual(
            PlayerTimelinePolicy.bufferedProgress(
                bufferedAhead: .infinity,
                playbackPosition: 35,
                duration: 100
            ),
            0.35
        )
        XCTAssertEqual(
            PlayerTimelinePolicy.bufferedProgress(
                bufferedAhead: 90,
                playbackPosition: 35,
                duration: 100
            ),
            1
        )
    }

    func test_handleCenterReachesExactTrackEndpoints() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)

        XCTAssertEqual(geometry.trackStart, 0, accuracy: 0.001)
        XCTAssertEqual(geometry.trackEnd, 320, accuracy: 0.001)
        XCTAssertEqual(geometry.handleCenter(position: 0), geometry.trackStart, accuracy: 0.001)
        XCTAssertEqual(geometry.handleCenter(position: 100), geometry.trackEnd, accuracy: 0.001)
        XCTAssertEqual(geometry.handleCenter(position: 50), 160, accuracy: 0.001)
    }

    func test_humpPeakIsTheMidpointAtThePlaybackPosition() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)
        let halfWidth = PlayerTimelineGeometry.humpHalfWidth(crownRadius: 22, shoulderRadius: 6)

        for position in [0.0, 12.5, 50, 87.5, 100] {
            let span = geometry.humpSpan(position: position, halfWidth: halfWidth)
            let midpoint = (span.lowerBound + span.upperBound) / 2
            XCTAssertEqual(midpoint, geometry.handleCenter(position: position), accuracy: 0.001, "\(position)")
            XCTAssertEqual(span.upperBound - span.lowerBound, halfWidth * 2, accuracy: 0.001)
        }
    }

    func test_humpHalfWidthMeetsShoulderTangentially() {
        // A shoulder fillet of radius r touching a crown circle of radius R
        // centered on the baseline sits sqrt(R^2 + 2Rr) from the peak.
        XCTAssertEqual(
            PlayerTimelineGeometry.humpHalfWidth(crownRadius: 22, shoulderRadius: 6),
            sqrt(22 * 22 + 2 * 22 * 6),
            accuracy: 0.001
        )
    }

    func test_playedColorEndsAtHumpPeakNotItsTrailingEdge() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)
        let halfWidth = PlayerTimelineGeometry.humpHalfWidth(crownRadius: 22, shoulderRadius: 6)

        for position in [1.0, 40, 99] {
            let played = geometry.playedSpan(position: position, capRadius: 3)
            let hump = geometry.humpSpan(position: position, halfWidth: halfWidth)
            let peak = (hump.lowerBound + hump.upperBound) / 2
            XCTAssertEqual(played.upperBound, peak, accuracy: 0.001, "\(position)")
            XCTAssertLessThan(played.upperBound, hump.upperBound)
            XCTAssertEqual(played.lowerBound, geometry.drawableSpan(capRadius: 3).lowerBound, accuracy: 0.001)
        }
    }

    func test_humpIsClippedToHalfAtTrackEndpoints() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)
        let halfWidth = PlayerTimelineGeometry.humpHalfWidth(crownRadius: 22, shoulderRadius: 6)
        let capRadius: CGFloat = 3
        let drawable = geometry.drawableSpan(capRadius: capRadius)

        // Only the track and its round caps are drawn.
        XCTAssertEqual(drawable.lowerBound, -capRadius, accuracy: 0.001)
        XCTAssertEqual(drawable.upperBound, 320 + capRadius, accuracy: 0.001)

        // At 0 the hump's leading half falls outside; at the duration its trailing half does.
        let start = geometry.humpSpan(position: 0, halfWidth: halfWidth)
        XCTAssertLessThan(start.lowerBound, drawable.lowerBound)
        XCTAssertEqual((start.lowerBound + start.upperBound) / 2, geometry.trackStart, accuracy: 0.001)
        let end = geometry.humpSpan(position: 100, halfWidth: halfWidth)
        XCTAssertGreaterThan(end.upperBound, drawable.upperBound)
        XCTAssertEqual((end.lowerBound + end.upperBound) / 2, geometry.trackEnd, accuracy: 0.001)
    }

    func test_bufferedSpanUsesTrackProgressAndSanitizesInput() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)
        let halfWidth: CGFloat = 20

        XCTAssertEqual(geometry.bufferedSpan(bufferedProgress: 0.5, capRadius: halfWidth).upperBound, 160, accuracy: 0.001)
        XCTAssertEqual(geometry.bufferedSpan(bufferedProgress: 2, capRadius: halfWidth).upperBound, 320, accuracy: 0.001)
        XCTAssertEqual(geometry.bufferedSpan(bufferedProgress: .nan, capRadius: halfWidth).upperBound, 0, accuracy: 0.001)
    }

    func test_touchMappingClampsOvershootToVideoEndpoints() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)

        XCTAssertEqual(geometry.position(forTouchX: -500) ?? -1, 0)
        XCTAssertEqual(geometry.position(forTouchX: 820) ?? -1, 100)
        XCTAssertEqual(geometry.position(forTouchX: 160) ?? -1, 50, accuracy: 0.001)
    }

    func test_invalidDurationHasNoTouchMapping() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: .infinity, dotDiameter: 12)
        XCTAssertNil(geometry.position(forTouchX: 160))
        XCTAssertEqual(geometry.handleCenter(position: 70), geometry.trackStart, accuracy: 0.001)
    }

    func test_endpointHitTargetsRemainFullWidthAndShiftInward() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)
        let startTarget = geometry.handleHitRect(
            centerX: geometry.handleCenter(position: 0),
            controlHeight: 64
        )
        let endTarget = geometry.handleHitRect(
            centerX: geometry.handleCenter(position: 100),
            controlHeight: 64
        )

        XCTAssertEqual(startTarget.width, PlayerTimelinePolicy.minimumTouchTarget)
        XCTAssertEqual(endTarget.width, PlayerTimelinePolicy.minimumTouchTarget)
        XCTAssertEqual(startTarget.minX, 0)
        XCTAssertEqual(endTarget.maxX, 320)
        XCTAssertEqual(startTarget.height, 64)
    }

    func test_dragSessionPreservesFingerOffsetWithoutInitialJump() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)
        let handleCenter = geometry.handleCenter(position: 50)
        let session = PlayerTimelineDragSession(
            initialTouchX: handleCenter + 22,
            handleCenterX: handleCenter
        )

        XCTAssertFalse(session.shouldBegin(at: handleCenter + 24))
        XCTAssertTrue(session.shouldBegin(at: handleCenter + 25))
        XCTAssertTrue(session.shouldProcess(at: handleCenter + 22, isEditing: true))
        XCTAssertEqual(
            session.previewPosition(at: handleCenter + 22, geometry: geometry) ?? -1,
            50,
            accuracy: 0.001
        )
        XCTAssertEqual(
            session.previewPosition(at: session.initialTouchX + geometry.trackWidth / 2, geometry: geometry) ?? -1,
            100,
            accuracy: 0.001
        )
    }

    func test_accessibilityAdjustmentsUseValidRangeAndNoopAtEndpoints() {
        XCTAssertEqual(
            PlayerTimelinePolicy.accessibilityAdjustedPosition(
                position: 45,
                duration: 100,
                direction: 1
            ),
            55
        )
        XCTAssertNil(
            PlayerTimelinePolicy.accessibilityAdjustedPosition(
                position: 0,
                duration: 100,
                direction: -1
            )
        )
        XCTAssertNil(
            PlayerTimelinePolicy.accessibilityAdjustedPosition(
                position: 100,
                duration: 100,
                direction: 1
            )
        )
        XCTAssertNil(
            PlayerTimelinePolicy.accessibilityAdjustedPosition(
                position: 50,
                duration: nil,
                direction: 1
            )
        )
    }

    func test_tvStepPreservesUpstreamDurationBasedAcceleration() {
        XCTAssertEqual(PlayerTimelinePolicy.tvScrubStep(duration: nil), 10)
        XCTAssertEqual(PlayerTimelinePolicy.tvScrubStep(duration: 60), 5)
        XCTAssertEqual(PlayerTimelinePolicy.tvScrubStep(duration: 18_000), 60)
        XCTAssertEqual(PlayerTimelinePolicy.tvDelta(duration: 3_000, consecutiveMoves: 1), 10)
        XCTAssertEqual(PlayerTimelinePolicy.tvDelta(duration: 3_000, consecutiveMoves: 8), 50)
    }

    func test_timeFormattingSupportsHoursAndRejectsNonFiniteInput() {
        XCTAssertEqual(PlayerTimelinePolicy.formatTime(65), "01:05")
        XCTAssertEqual(PlayerTimelinePolicy.formatTime(3_661), "1:01:01")
        XCTAssertEqual(PlayerTimelinePolicy.formatTime(.nan), "00:00")
    }

    func test_editingLifecycleBeginsAndFinishesExactlyOnce() {
        var lifecycle = PlayerTimelineEditingLifecycle()

        XCTAssertTrue(lifecycle.begin())
        XCTAssertFalse(lifecycle.begin())
        XCTAssertTrue(lifecycle.finish())
        XCTAssertFalse(lifecycle.finish())
    }

    func test_newCommitGenerationRejectsStaleTimer() {
        var generation = PlayerTimelineCommitGeneration()
        let first = generation.schedule()
        let second = generation.schedule()

        XCTAssertFalse(generation.isCurrent(first))
        XCTAssertTrue(generation.isCurrent(second))
        generation.invalidate()
        XCTAssertFalse(generation.isCurrent(second))
    }

    // MARK: - Hump while paused

    func test_humpIsRaisedWhilePlayingOrScrubbingAndFlatWhilePaused() {
        XCTAssertEqual(PlayerTimelinePolicy.humpRise(isPaused: false, isScrubbing: false), 1)
        XCTAssertEqual(PlayerTimelinePolicy.humpRise(isPaused: true, isScrubbing: false), 0)
        XCTAssertEqual(PlayerTimelinePolicy.humpRise(isPaused: true, isScrubbing: true), 1, "A scrub keeps the hump")
        XCTAssertEqual(PlayerTimelinePolicy.humpRise(isPaused: false, isScrubbing: true), 1)
    }

    func test_flatTrackHasNoHumpSpanAndHeightFollowsTheRise() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)
        let halfWidth = PlayerTimelineGeometry.humpHalfWidth(crownRadius: 22, shoulderRadius: 6)
        XCTAssertNil(geometry.raisedHumpSpan(position: 50, halfWidth: halfWidth, rise: 0), "Paused: no hump, only the dot")
        XCTAssertEqual(geometry.raisedHumpSpan(position: 50, halfWidth: halfWidth, rise: 1), geometry.humpSpan(position: 50, halfWidth: halfWidth))
        XCTAssertNotNil(geometry.raisedHumpSpan(position: 50, halfWidth: halfWidth, rise: 0.2))
        XCTAssertEqual(PlayerTimelineGeometry.humpHeight(fullHeight: 22, rise: 0), 0)
        XCTAssertEqual(PlayerTimelineGeometry.humpHeight(fullHeight: 22, rise: 0.5), 11)
        XCTAssertEqual(PlayerTimelineGeometry.humpHeight(fullHeight: 22, rise: 1), 22)
        XCTAssertEqual(PlayerTimelineGeometry.humpHeight(fullHeight: 22, rise: 3), 22)
        XCTAssertEqual(PlayerTimelineGeometry.humpHeight(fullHeight: 22, rise: -1), 0)
    }

    func test_playedSpanEndsAtTheDotWhetherRaisedOrFlat() {
        let geometry = PlayerTimelineGeometry(width: 320, duration: 100, dotDiameter: 12)
        let halfWidth = PlayerTimelineGeometry.humpHalfWidth(crownRadius: 22, shoulderRadius: 6)
        for position in [1.0, 25, 50, 99] {
            // The played span does not depend on the rise: it always ends at the dot, the hump's peak.
            XCTAssertEqual(
                geometry.playedSpan(position: position, capRadius: 3).upperBound,
                geometry.handleCenter(position: position),
                accuracy: 0.001
            )
        }
        // At the ends the clipped half's cap takes one color: nothing played at 0, everything at the duration.
        let start = geometry.playedSpan(position: 0, capRadius: 3)
        XCTAssertEqual(start.upperBound - start.lowerBound, 0, accuracy: 0.001)
        XCTAssertEqual(geometry.playedSpan(position: 100, capRadius: 3), geometry.drawableSpan(capRadius: 3))
    }

    func test_curveFlattensToTheTrackAtRiseZero() {
        let full = PlayerTimelineCurve.fullHumpHeight
        func bounds(rise: CGFloat) -> CGRect {
            // A zero-length track isolates the hump, centered on the dot.
            PlayerTimelineCurve(trackStart: 160, trackEnd: 160, handleCenter: 160, rise: rise)
                .path(in: CGRect(x: 0, y: 0, width: 320, height: 100))
                .boundingRect
        }
        XCTAssertEqual(bounds(rise: 0).height, 0, accuracy: 0.001, "Paused: a flat track")
        XCTAssertEqual(bounds(rise: 1).height, full, accuracy: 0.01, "Playing: the full hump")
        XCTAssertEqual(bounds(rise: 0.5).height, full / 2, accuracy: 0.01)
        XCTAssertEqual(bounds(rise: 1).midX, 160, accuracy: 0.01, "The peak stays over the dot")
        XCTAssertEqual(bounds(rise: 0).maxY, bounds(rise: 1).maxY, accuracy: 0.001, "The track line does not move")
        var curve = PlayerTimelineCurve(trackStart: 0, trackEnd: 320, handleCenter: 160, rise: 1)
        curve.animatableData = 0.25
        XCTAssertEqual(curve.rise, 0.25, "The rise animates")
    }

    func test_curveIsCutAtTheTrackEndsSoTheStrokeCapRoundsTheHalfHump() {
        let full = PlayerTimelineCurve.fullHumpHeight
        let rect = CGRect(x: 0, y: 0, width: 320, height: 100)
        let start = PlayerTimelineCurve(trackStart: 0, trackEnd: 320, handleCenter: 0, rise: 1, clipRange: 0...320)
            .path(in: rect).boundingRect
        XCTAssertEqual(start.minX, 0, accuracy: 0.01, "Nothing is drawn before the track starts")
        XCTAssertEqual(start.maxX, 320, accuracy: 0.01)
        XCTAssertEqual(start.height, full, accuracy: 0.01, "The half hump keeps its full height")

        let end = PlayerTimelineCurve(trackStart: 0, trackEnd: 320, handleCenter: 320, rise: 1, clipRange: 0...320)
            .path(in: rect).boundingRect
        XCTAssertEqual(end.maxX, 320, accuracy: 0.01, "Nothing is drawn past the track's end")
        XCTAssertEqual(end.height, full, accuracy: 0.01)

        let unclipped = PlayerTimelineCurve(trackStart: 0, trackEnd: 320, handleCenter: 0, rise: 1)
            .path(in: rect).boundingRect
        XCTAssertLessThan(unclipped.minX, 0, "Without a clip the whole hump is drawn")
    }
}
