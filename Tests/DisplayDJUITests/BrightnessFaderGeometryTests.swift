import CoreGraphics
import Testing

@testable import DisplayDJUI

@Suite("Brightness fader geometry")
struct BrightnessFaderGeometryTests {

  @Test("Endpoints and interior percentages round-trip between centerX and percent")
  func roundTripsCenterAndPercent() {
    let width: CGFloat = 276
    for pct in [0.0, 12.0, 50.0, 68.0, 100.0] {
      let cx = BrightnessFaderGeometry.centerX(forPercent: pct, inWidth: width)
      let back = BrightnessFaderGeometry.percent(atX: cx, inWidth: width)
      #expect(back == pct)
    }
  }

  @Test("Cap stays inside the recessed channel with 3pt breathing room at both ends")
  func capStaysInsideChannel() {
    let bounds = CGRect(x: 0, y: 0, width: 300, height: BrightnessFaderGeometry.hitHeight)
    let channel = BrightnessFaderGeometry.channelRect(inBounds: bounds)
    let leftCap = BrightnessFaderGeometry.capRect(forPercent: 0, inBounds: bounds)
    let rightCap = BrightnessFaderGeometry.capRect(forPercent: 100, inBounds: bounds)

    #expect(leftCap.minX - channel.minX == 3)
    #expect(channel.maxX - rightCap.maxX == 3)
    #expect(leftCap.minY > channel.minY)
    #expect(rightCap.maxY < channel.maxY)
    #expect(leftCap.width == BrightnessFaderGeometry.capWidth)
    #expect(leftCap.height == BrightnessFaderGeometry.capHeight)
  }

  @Test("Grabbing inside the cap preserves offset while clicking empty channel jumps")
  func grabOffsetHandlesCapAndTrackDifferently() {
    let width: CGFloat = 300
    let current = 50.0
    let capCenter = BrightnessFaderGeometry.centerX(forPercent: current, inWidth: width)

    let insideGrab = BrightnessFaderGeometry.grabOffset(
      pointerX: capCenter + 6,
      currentPercent: current,
      inWidth: width
    )
    #expect(insideGrab == 6)
    #expect(
      BrightnessFaderGeometry.percent(
        atX: capCenter + 6,
        grabOffset: insideGrab,
        inWidth: width
      ) == current
    )

    let outsideClick = BrightnessFaderGeometry.grabOffset(
      pointerX: capCenter + 50,
      currentPercent: current,
      inWidth: width
    )
    #expect(outsideClick == 0)
  }

  @Test("Clicking either endpoint region always reaches 0% or 100%, and grabbing the cap edge reaches visual stops")
  func endpointRegionsAndCapEdgesNeverTrapValues() {
    let inset = BrightnessFaderGeometry.endpointInset
    let halfCap = BrightnessFaderGeometry.capWidth / 2
    for width in [CGFloat(284), 308] {
      for current in [96.0, 97.0, 98.0, 99.0] {
        let rightTick = width - inset
        let offset = BrightnessFaderGeometry.grabOffset(pointerX: rightTick, currentPercent: current, inWidth: width)
        #expect(offset == 0)
        #expect(BrightnessFaderGeometry.percent(atX: rightTick, grabOffset: offset, inWidth: width) == 100)
        #expect(BrightnessFaderGeometry.percent(atX: width - 3, grabOffset: 0, inWidth: width) == 100)
      }
      for current in [1.0, 2.0, 3.0, 4.0] {
        let leftTick = inset
        let offset = BrightnessFaderGeometry.grabOffset(pointerX: leftTick, currentPercent: current, inWidth: width)
        #expect(offset == 0)
        #expect(BrightnessFaderGeometry.percent(atX: leftTick, grabOffset: offset, inWidth: width) == 0)
        #expect(BrightnessFaderGeometry.percent(atX: 3, grabOffset: 0, inWidth: width) == 0)
      }

      let midCenter = BrightnessFaderGeometry.centerX(forPercent: 50, inWidth: width)
      let rightEdgeGrab = BrightnessFaderGeometry.grabOffset(pointerX: midCenter + halfCap, currentPercent: 50, inWidth: width)
      #expect(rightEdgeGrab == halfCap)
      #expect(BrightnessFaderGeometry.percent(atX: width - 3, grabOffset: rightEdgeGrab, inWidth: width) == 100)

      let leftEdgeGrab = BrightnessFaderGeometry.grabOffset(pointerX: midCenter - halfCap, currentPercent: 50, inWidth: width)
      #expect(leftEdgeGrab == -halfCap)
      #expect(BrightnessFaderGeometry.percent(atX: 3, grabOffset: leftEdgeGrab, inWidth: width) == 0)

      let atMaxOffset = BrightnessFaderGeometry.grabOffset(pointerX: width - inset + 8, currentPercent: 100, inWidth: width)
      #expect(atMaxOffset == 8)
      #expect(BrightnessFaderGeometry.percent(atX: width - inset + 8, grabOffset: atMaxOffset, inWidth: width) == 100)

      let atMinOffset = BrightnessFaderGeometry.grabOffset(pointerX: inset - 8, currentPercent: 0, inWidth: width)
      #expect(atMinOffset == -8)
      #expect(BrightnessFaderGeometry.percent(atX: inset - 8, grabOffset: atMinOffset, inWidth: width) == 0)
    }
  }

  @Test("Out-of-bounds coordinates clamp cleanly to 0 and 100")
  func clampsOutOfBounds() {
    let width: CGFloat = 300
    #expect(BrightnessFaderGeometry.percent(atX: -40, inWidth: width) == 0)
    #expect(BrightnessFaderGeometry.percent(atX: 0, inWidth: width) == 0)
    #expect(BrightnessFaderGeometry.percent(atX: 299, inWidth: width) == 100)
    #expect(BrightnessFaderGeometry.percent(atX: 500, inWidth: width) == 100)
  }

  @Test("Zero and narrow widths never divide by zero or overflow")
  func zeroAndNarrowWidthsAreSafe() {
    for width in [CGFloat(0), 12, 24] {
      #expect(BrightnessFaderGeometry.travel(forWidth: width) == 0)
      #expect(BrightnessFaderGeometry.percent(atX: 10, inWidth: width) == 0)
      #expect(BrightnessFaderGeometry.grabOffset(pointerX: 10, currentPercent: 50, inWidth: width) == 0)
      let cx = BrightnessFaderGeometry.centerX(forPercent: 50, inWidth: width)
      #expect(cx.isFinite)
      #expect(cx == width / 2)
    }
    #expect(BrightnessFaderGeometry.ticks(inWidth: 0).isEmpty)
  }

  @Test("Non-finite inputs fall back safely to zero")
  func nonFiniteInputsAreSafe() {
    #expect(BrightnessFaderGeometry.travel(forWidth: .nan) == 0)
    #expect(BrightnessFaderGeometry.travel(forWidth: .infinity) == 0)
    #expect(BrightnessFaderGeometry.percent(atX: .nan, inWidth: 300) == 0)
    #expect(BrightnessFaderGeometry.percent(atX: 150, grabOffset: .infinity, inWidth: 300) == 0)
    #expect(BrightnessFaderGeometry.centerX(forPercent: .nan, inWidth: 300) == BrightnessFaderGeometry.endpointInset)
    #expect(BrightnessFaderGeometry.grabOffset(pointerX: .nan, currentPercent: 50, inWidth: 300) == 0)
  }

  @Test("Ticks include 11 positions with major ticks aligned at 0%, 50%, and 100%")
  func ticksAlignWithCapCenters() {
    let width: CGFloat = 300
    let ticks = BrightnessFaderGeometry.ticks(inWidth: width)
    #expect(ticks.count == 11)
    let majors = ticks.filter(\.isMajor).map(\.percent)
    #expect(majors == [0, 50, 100])
    for tick in ticks {
      #expect(tick.x == BrightnessFaderGeometry.centerX(forPercent: Double(tick.percent), inWidth: width))
    }
  }
}
