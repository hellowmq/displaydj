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
    // Keeping the pointer at the exact grab spot produces zero jump.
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
