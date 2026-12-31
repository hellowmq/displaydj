import CoreGraphics
import DisplayDJUI

/// The geometry of the precision hard-candy brightness fader, named.
///
/// Proxied to `BrightnessFaderGeometry` in `DisplayDJUI` so DisplayDJ Full (SwiftUI) and
/// DisplayDJ Lite (AppKit) share one mathematical contract without duplicating constants.
enum BrightnessSliderMetrics {
  /// Visual height of the recessed fader channel.
  static let trackHeight: CGFloat = BrightnessFaderGeometry.channelHeight

  /// Corner radius of the recessed fader channel.
  static let channelCornerRadius: CGFloat = BrightnessFaderGeometry.channelCornerRadius

  /// Width of the sculpted PBT hard-candy fader cap.
  static let capWidth: CGFloat = BrightnessFaderGeometry.capWidth

  /// Height of the sculpted PBT hard-candy fader cap.
  static let capHeight: CGFloat = BrightnessFaderGeometry.capHeight

  /// Corner radius of the fader cap body.
  static let capCornerRadius: CGFloat = BrightnessFaderGeometry.capCornerRadius

  /// Inset from the cap edge to its inner concave dish.
  static let dishInset: CGFloat = BrightnessFaderGeometry.dishInset

  /// Corner radius of the inner concave dish.
  static let dishCornerRadius: CGFloat = BrightnessFaderGeometry.dishCornerRadius

  /// Width of the high-contrast center indicator line on the cap.
  static let indicatorWidth: CGFloat = BrightnessFaderGeometry.indicatorWidth

  /// Height of the high-contrast center indicator line on the cap.
  static let indicatorHeight: CGFloat = BrightnessFaderGeometry.indicatorHeight

  /// Distance from each horizontal edge to the cap center at 0% and 100%.
  static let endpointInset: CGFloat = BrightnessFaderGeometry.endpointInset

  /// Height of the row, which is also the pointer's target.
  static let hitHeight: CGFloat = BrightnessFaderGeometry.hitHeight

  /// Height of the keyboard focus ring, checked against `hitHeight`.
  static let focusRingHeight: CGFloat = BrightnessFaderGeometry.focusRingHeight

  /// Corner radius of the keyboard focus ring.
  static let focusRingCornerRadius: CGFloat = BrightnessFaderGeometry.focusRingCornerRadius
}
