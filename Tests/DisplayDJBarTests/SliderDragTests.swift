import CoreGraphics
import DisplayDJUI
import Foundation
import Testing

@testable import DisplayDJBar

@Suite("Slider drag settling")
struct SliderDragTests {

  private let width: CGFloat = 248
  private let inset = BrightnessFaderGeometry.endpointInset

  // MARK: - Handing rendering back to the value binding

  @Test("Settling reports the binding value, not only the committed number")
  func settlePublishesBindingValue() {
    let settled = SliderDrag.settle(dragValue: 73)
    #expect(settled.committed == 73)
    #expect(settled.value == 73)
  }

  @Test("The settled value and the committed value never disagree")
  func settledValueMatchesCommitted() {
    for raw in [0.0, 0.4, 12.5, 49.6, 50.0, 87.2, 99.5, 100.0] {
      let settled = SliderDrag.settle(dragValue: raw)
      #expect(settled.value == Double(settled.committed))
    }
  }

  @Test("A fractional drag position settles to a whole percentage")
  func settleRounds() {
    #expect(SliderDrag.settle(dragValue: 49.6).committed == 50)
    #expect(SliderDrag.settle(dragValue: 49.4).committed == 49)
  }

  @Test("Positions beyond the track settle inside the range")
  func settleClamps() {
    #expect(SliderDrag.settle(dragValue: -20).committed == 0)
    #expect(SliderDrag.settle(dragValue: 140).committed == 100)
    #expect(SliderDrag.settle(dragValue: -20).value == 0)
    #expect(SliderDrag.settle(dragValue: 140).value == 100)
  }

  // MARK: - Keeping the binding current during a drag

  @Test("Tracking a movement reports the binding value, not only the published number")
  func trackPublishesBindingValue() {
    let tracked = SliderDrag.track(atX: width / 2, width: width)
    #expect(tracked.published == 50)
    #expect(tracked.value == 50)
  }

  @Test("The tracked value and the published value never disagree")
  func trackedValueMatchesPublished() {
    for locationX in stride(from: CGFloat(-20), through: 300, by: 17) {
      let tracked = SliderDrag.track(atX: locationX, width: width)
      #expect(tracked.value == Double(tracked.published))
    }
  }

  @Test("Releasing the finger at the last tracked position changes nothing")
  func trackAgreesWithSettle() {
    for locationX in stride(from: CGFloat(0), through: width, by: 11) {
      let tracked = SliderDrag.track(atX: locationX, width: width)
      let settled = SliderDrag.settle(dragValue: tracked.value)
      #expect(settled.committed == tracked.published)
      #expect(settled.value == tracked.value)
    }
  }

  @Test("Tracking accounts for endpoint inset and grab offset without jumping")
  func trackRespectsGrabOffset() {
    let startCenter = BrightnessFaderGeometry.centerX(forPercent: 50, inWidth: width)
    let offset = BrightnessFaderGeometry.grabOffset(
      pointerX: startCenter + 5,
      currentPercent: 50,
      inWidth: width
    )
    let stayed = SliderDrag.track(atX: startCenter + 5, width: width, grabOffset: offset)
    #expect(stayed.published == 50)
    let movedToRightEnd = SliderDrag.track(atX: width - inset + offset, width: width, grabOffset: offset)
    #expect(movedToRightEnd.published == 100)
  }

  @Test("Tracking uses the measured width and clamps to the range")
  func trackFollowsMeasuredWidthAndClamps() {
    #expect(SliderDrag.track(atX: 120, width: 240).published == 50)
    #expect(SliderDrag.track(atX: inset, width: width).published == 0)
    #expect(SliderDrag.track(atX: width - inset, width: width).published == 100)
    #expect(SliderDrag.track(atX: -30, width: width).published == 0)
    #expect(SliderDrag.track(atX: 400, width: width).published == 100)
    #expect(SliderDrag.track(atX: 50, width: 0).published == 0)
  }

  // MARK: - Position to value

  @Test("The effective travel endpoints map exactly to 0% and 100%")
  func endpointsAreExact() {
    #expect(SliderDrag.value(atX: inset, width: width) == 0)
    #expect(SliderDrag.value(atX: width - inset, width: width) == 100)
  }

  @Test("The midpoint of the real width is the midpoint of the range")
  func midpointIsExact() {
    #expect(SliderDrag.value(atX: width / 2, width: width) == 50)
  }

  @Test("Conversion follows the measured width rather than a fixed one")
  func followsMeasuredWidth() {
    let narrowWidth: CGFloat = 200
    let targetX: CGFloat = 80
    let expectedNarrow = ((Double(targetX - inset) / Double(narrowWidth - 2 * inset)) * 100).rounded()
    let expectedWide = ((Double(targetX - inset) / Double(width - 2 * inset)) * 100).rounded()
    #expect(SliderDrag.value(atX: targetX, width: narrowWidth) == expectedNarrow)
    #expect(SliderDrag.value(atX: targetX, width: width) == expectedWide)
    #expect(expectedNarrow != expectedWide)
  }

  @Test("Positions outside the track are clamped to the range")
  func clampsOutOfBounds() {
    #expect(SliderDrag.value(atX: -30, width: width) == 0)
    #expect(SliderDrag.value(atX: 400, width: width) == 100)
  }

  @Test("Zero and narrow widths yield zero instead of dividing by zero")
  func zeroAndNarrowWidthsAreSafe() {
    #expect(SliderDrag.value(atX: 50, width: 0) == 0)
    #expect(SliderDrag.value(atX: 12, width: 2 * inset) == 0)
  }

  @Test("Clicking the 100% tick from 98% or dragging the cap edge to visual stop reaches 100%")
  func endpointDoesNotCapAt98() {
    let rightTick = width - inset
    let offset = BrightnessFaderGeometry.grabOffset(pointerX: rightTick, currentPercent: 98, inWidth: width)
    #expect(SliderDrag.track(atX: rightTick, width: width, grabOffset: offset).published == 100)

    let mid = BrightnessFaderGeometry.centerX(forPercent: 50, inWidth: width)
    let halfCap = BrightnessFaderGeometry.capWidth / 2
    let edgeOffset = BrightnessFaderGeometry.grabOffset(pointerX: mid + halfCap, currentPercent: 50, inWidth: width)
    #expect(SliderDrag.track(atX: width - 3, width: width, grabOffset: edgeOffset).published == 100)
  }
}
