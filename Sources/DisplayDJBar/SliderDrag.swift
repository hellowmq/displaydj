import CoreGraphics
import DisplayDJUI

/// The brightness slider's value arithmetic, kept out of the view so it can be tested.
///
/// The control renders from one of two variables depending on a mode flag: `dragValue` while
/// a drag is in progress, `value` otherwise. Every mode flip therefore hands rendering to a
/// variable that the other mode was not maintaining, so the handover is only safe if the
/// incoming variable is brought up to date in the same step. Expressing the settled state as
/// a value makes that obligation explicit instead of leaving it to be remembered at each
/// call site — it was remembered on the keyboard path and forgotten on the drag path.
///
/// The `value` binding additionally has a second reader: the owning card renders its own
/// header from it and cannot see `dragValue` at all, which is private to the slider. So the
/// binding must stay current *throughout* a drag, not only once it ends. Both `track` and
/// `settle` therefore return the binding value alongside the number to publish, which is why
/// neither of them is a bare `Int`.
enum SliderDrag {

  /// The state the slider settles into when a drag ends.
  struct Settled: Equatable {
    /// What both `value` and `dragValue` must hold once the gesture is over.
    let value: Double
    /// What is sent to the hardware.
    let committed: Int
  }

  /// Resolves the end of a drag.
  static func settle(dragValue: Double) -> Settled {
    let committed = BrightnessAccessibility.clamp(Int(dragValue.rounded()))
    return Settled(value: Double(committed), committed: committed)
  }

  /// The state the slider moves through while the finger is still down.
  struct Tracked: Equatable {
    /// What both `value` and `dragValue` must hold while the drag continues.
    let value: Double
    /// What is published to the hardware for this movement.
    let published: Int
  }

  /// Resolves one movement within a drag using the shared fader travel and optional cap grab offset.
  static func track(
    atX locationX: CGFloat,
    width: CGFloat,
    grabOffset: CGFloat = 0
  ) -> Tracked {
    let raw = value(atX: locationX, width: width, grabOffset: grabOffset)
    let published = BrightnessAccessibility.clamp(Int(raw.rounded()))
    return Tracked(value: Double(published), published: published)
  }

  /// Converts a horizontal pointer position into a brightness percentage using the shared
  /// `BrightnessFaderGeometry` endpoint inset and optional grab offset.
  static func value(
    atX locationX: CGFloat,
    width: CGFloat,
    grabOffset: CGFloat = 0
  ) -> Double {
    BrightnessFaderGeometry.percent(atX: locationX, grabOffset: grabOffset, inWidth: width)
  }
}
