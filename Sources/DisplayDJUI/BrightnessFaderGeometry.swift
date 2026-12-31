import CoreGraphics

/// Shared geometry for the 70% A + 30% E precision hard-candy brightness fader.
///
/// Keeping the channel, cap, endpoint inset, tick marks, and pointer-to-value math in one pure
/// type guarantees that DisplayDJ Full (SwiftUI) and DisplayDJ Lite (AppKit) share identical
/// coordinates and feel while keeping product logic strictly separated.
public enum BrightnessFaderGeometry {
  public struct TickMark: Equatable, Sendable {
    public let percent: Int
    public let x: CGFloat
    public let isMajor: Bool

    public init(percent: Int, x: CGFloat, isMajor: Bool) {
      self.percent = percent
      self.x = x
      self.isMajor = isMajor
    }
  }

  /// Height of the row that serves as the pointer hit target.
  public static let hitHeight: CGFloat = 36

  /// Visible height of the recessed fader channel.
  public static let channelHeight: CGFloat = 26

  /// Corner radius of the recessed fader channel.
  public static let channelCornerRadius: CGFloat = 7

  /// Width of the sculpted PBT hard-candy fader cap.
  public static let capWidth: CGFloat = 18

  /// Height of the sculpted PBT hard-candy fader cap.
  public static let capHeight: CGFloat = 22

  /// Corner radius of the fader cap body.
  public static let capCornerRadius: CGFloat = 4

  /// Inset from the cap edge to its inner concave dish.
  public static let dishInset: CGFloat = 2

  /// Corner radius of the inner concave dish.
  public static let dishCornerRadius: CGFloat = 2.5

  /// Width of the high-contrast indicator line centered on the cap.
  public static let indicatorWidth: CGFloat = 2

  /// Height of the high-contrast indicator line centered on the cap.
  public static let indicatorHeight: CGFloat = 11

  /// Distance from each horizontal edge to the cap center at 0% and 100%.
  /// Leaves 3pt of breathing room outside the 18pt cap inside the channel at both ends.
  public static let endpointInset: CGFloat = 12

  /// Height of the keyboard focus ring drawn around the channel.
  public static let focusRingHeight: CGFloat = 32

  /// Corner radius of the keyboard focus ring.
  public static let focusRingCornerRadius: CGFloat = 9

  /// Number of tick marks along the channel (0%, 10%, ..., 100%).
  public static let tickCount: Int = 11

  /// Extra horizontal margin on each side of the cap counted as grabbing the cap rather than
  /// jumping directly to a point on the empty channel.
  public static let capGrabSlop: CGFloat = 2

  /// Effective horizontal travel distance between the 0% and 100% cap centers.
  public static func travel(forWidth width: CGFloat) -> CGFloat {
    guard width.isFinite, width > 2 * endpointInset else { return 0 }
    return width - 2 * endpointInset
  }

  /// Horizontal center position of the cap for a brightness percentage in `0...100`.
  public static func centerX(forPercent percent: Double, inWidth width: CGFloat) -> CGFloat {
    guard width.isFinite, width > 0 else { return 0 }
    let span = travel(forWidth: width)
    guard span > 0 else { return width / 2 }
    let clamped = clampedPercent(percent)
    return endpointInset + span * CGFloat(clamped / 100)
  }

  /// Bounds of the recessed channel centered vertically inside `bounds`.
  public static func channelRect(inBounds bounds: CGRect) -> CGRect {
    CGRect(
      x: bounds.minX,
      y: bounds.midY - channelHeight / 2,
      width: max(0, bounds.width),
      height: channelHeight
    )
  }

  /// Bounds of the fader cap centered at the given brightness percentage inside `bounds`.
  public static func capRect(forPercent percent: Double, inBounds bounds: CGRect) -> CGRect {
    let center = bounds.minX + centerX(forPercent: percent, inWidth: bounds.width)
    return CGRect(
      x: center - capWidth / 2,
      y: bounds.midY - capHeight / 2,
      width: capWidth,
      height: capHeight
    )
  }

  /// Converts a pointer x-coordinate (with optional cap grab offset) into a rounded whole
  /// brightness percentage in `0...100`.
  public static func percent(
    atX x: CGFloat,
    grabOffset: CGFloat = 0,
    inWidth width: CGFloat
  ) -> Double {
    let span = travel(forWidth: width)
    guard span > 0, x.isFinite, grabOffset.isFinite else { return 0 }
    let ratio = max(0, min(1, (x - grabOffset - endpointInset) / span))
    return (Double(ratio) * 100).rounded()
  }

  /// Returns the offset between the pointer and the current cap center when grabbing the cap so
  /// dragging never jumps. Clicking the empty channel returns `0` for direct positioning.
  public static func grabOffset(
    pointerX: CGFloat,
    currentPercent: Double,
    inWidth width: CGFloat
  ) -> CGFloat {
    guard pointerX.isFinite, travel(forWidth: width) > 0 else { return 0 }
    let currentCenter = centerX(forPercent: currentPercent, inWidth: width)
    let delta = pointerX - currentCenter
    return abs(delta) <= capWidth / 2 + capGrabSlop ? delta : 0
  }

  /// Returns the 11 tick marks (every 10%), with 0%, 50%, and 100% marked as major ticks.
  public static func ticks(inWidth width: CGFloat) -> [TickMark] {
    guard width.isFinite, width > 0 else { return [] }
    let step = 100 / max(1, tickCount - 1)
    return (0..<tickCount).map { index in
      let pct = index * step
      return TickMark(
        percent: pct,
        x: centerX(forPercent: Double(pct), inWidth: width),
        isMajor: pct == 0 || pct == 50 || pct == 100
      )
    }
  }

  private static func clampedPercent(_ percent: Double) -> Double {
    guard percent.isFinite else { return 0 }
    return max(0, min(100, percent))
  }
}
