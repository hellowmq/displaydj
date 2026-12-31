import AppKit
import DisplayDJUI
import SwiftUI

/// AppKit input and accessibility, styled as the shared 70% A + 30% E precision fader.
struct LiteBrightnessSlider: NSViewRepresentable {
  @Binding var value: Double
  @Binding var dragging: Bool
  let enabled: Bool
  let hasReading: Bool
  let name: String
  let submit: (Int) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(self) }
  func makeNSView(context: Context) -> LiteNativeBrightnessSlider {
    let view = LiteNativeBrightnessSlider(frame: .zero)
    view.cell = LiteBrightnessSliderCell()
    view.minValue = 0; view.maxValue = 100
    view.isContinuous = true
    view.target = context.coordinator
    view.action = #selector(Coordinator.changed(_:))
    view.onTracking = { [weak coordinator = context.coordinator, weak view] active in
      if active { coordinator?.lastSubmitted = nil }
      if coordinator?.updatingView == true {
        Task { @MainActor [weak coordinator, weak view] in
          guard view?.trackingBrightness == active else { return }
          coordinator?.parent.dragging = active
        }
      } else { coordinator?.parent.dragging = active }
    }
    view.onDiscreteStep = { [weak coordinator = context.coordinator] in coordinator?.lastSubmitted = nil }
    return view
  }

  func updateNSView(_ view: LiteNativeBrightnessSlider, context: Context) {
    context.coordinator.updatingView = true
    defer { context.coordinator.updatingView = false }
    context.coordinator.parent = self
    let nextEnabled = enabled && hasReading
    var needsRedraw = false
    if view.hasReading != hasReading {
      view.hasReading = hasReading
      needsRedraw = true
    }
    if view.isEnabled != nextEnabled {
      view.isEnabled = nextEnabled
      needsRedraw = true
    }
    if !view.trackingBrightness && view.doubleValue != value {
      view.doubleValue = value
      needsRedraw = true
    }
    view.setAccessibilityLabel("\(name) 亮度")
    view.setAccessibilityHelp(enabled ? "按左右方向键以 5% 为步进调节" : "亮度未确认或操作进行中")
    if needsRedraw { view.needsDisplay = true }
  }

  static func dismantleNSView(_ view: LiteNativeBrightnessSlider, coordinator: Coordinator) {
    coordinator.updatingView = true
    defer { coordinator.updatingView = false }
    view.cancelTracking()
    view.onTracking = nil
    view.onDiscreteStep = nil
    view.target = nil
  }

  @MainActor final class Coordinator: NSObject {
    var parent: LiteBrightnessSlider
    var lastSubmitted: Int?
    var updatingView = false
    init(_ parent: LiteBrightnessSlider) { self.parent = parent }
    @objc func changed(_ slider: NSSlider) {
      let value = min(100, max(0, Int(slider.doubleValue.rounded())))
      slider.doubleValue = Double(value)
      parent.value = Double(value)
      guard lastSubmitted != value else { return }
      lastSubmitted = value
      parent.submit(value)
    }
  }
}

final class LiteNativeBrightnessSlider: NSSlider {
  var hasReading = false { didSet { if !hasReading { cancelTracking() } } }
  override var isEnabled: Bool { didSet { if !isEnabled { cancelTracking() } } }
  private(set) var trackingBrightness = false
  var onTracking: ((Bool) -> Void)?
  var onDiscreteStep: (() -> Void)?
  private var trackingOffset: CGFloat = 0
  override var intrinsicContentSize: NSSize {
    NSSize(width: NSView.noIntrinsicMetric, height: BrightnessFaderGeometry.hitHeight)
  }
  override var acceptsFirstResponder: Bool { isEnabled }

  override func mouseDown(with event: NSEvent) {
    guard isEnabled, hasReading else { return }
    cancelTracking()
    window?.makeFirstResponder(self)
    let point = convert(event.locationInWindow, from: nil)
    trackingOffset = BrightnessFaderGeometry.grabOffset(
      pointerX: point.x,
      currentPercent: doubleValue,
      inWidth: bounds.width
    )
    trackingBrightness = true
    onTracking?(true)
    track(event)
  }

  override func mouseDragged(with event: NSEvent) { track(event) }
  override func mouseUp(with event: NSEvent) {
    guard trackingBrightness else { return }
    track(event)
    cancelTracking()
  }

  /// End only the input gesture. Already submitted hardware transactions keep
  /// their own verification/rollback semantics; cancellation never writes an undo.
  func cancelTracking() {
    guard trackingBrightness else { return }
    trackingBrightness = false
    trackingOffset = 0
    onTracking?(false)
  }

  override func viewWillMove(toWindow newWindow: NSWindow?) {
    cancelTracking()
    let center = NotificationCenter.default
    center.removeObserver(self)
    if let newWindow {
      for name in [NSWindow.didResignKeyNotification, NSWindow.willCloseNotification,
                   NSWindow.didMiniaturizeNotification] {
        center.addObserver(self, selector: #selector(interrupted), name: name, object: newWindow)
      }
      for name in [NSApplication.didResignActiveNotification, NSApplication.didHideNotification] {
        center.addObserver(self, selector: #selector(interrupted), name: name, object: NSApp)
      }
    }
    super.viewWillMove(toWindow: newWindow)
  }

  @objc private func interrupted(_ notification: Notification) { cancelTracking(); needsDisplay = true }
  override func viewDidHide() { cancelTracking(); super.viewDidHide() }
  deinit { NotificationCenter.default.removeObserver(self) }

  private func track(_ event: NSEvent) {
    guard trackingBrightness, isEnabled, hasReading,
          BrightnessFaderGeometry.travel(forWidth: bounds.width) > 0 else { return }
    let x = convert(event.locationInWindow, from: nil).x
    doubleValue = BrightnessFaderGeometry.percent(
      atX: x,
      grabOffset: trackingOffset,
      inWidth: bounds.width
    )
    sendAction(action, to: target)
    needsDisplay = true
  }

  override func keyDown(with event: NSEvent) {
    switch event.keyCode {
    case 123, 125: step(-5)
    case 124, 126: step(5)
    case 53 where trackingBrightness: cancelTracking()
    case 48: moveFocus(backward: event.modifierFlags.contains(.shift))
    default: super.keyDown(with: event)
    }
  }
  override func accessibilityValue() -> Any? { hasReading ? doubleValue : nil }
  override func accessibilityValueDescription() -> String? { hasReading ? "\(Int(doubleValue.rounded()))%" : "未知" }
  override func accessibilityPerformIncrement() -> Bool { step(5) }
  override func accessibilityPerformDecrement() -> Bool { step(-5) }

  private func moveFocus(backward: Bool) {
    guard let window, let root = window.contentView else { return }
    // NSHostingView does not always link representables into AppKit's key loop.
    // Prefer its native loop; otherwise keep both screen faders keyboard reachable.
    let linked = backward ? previousValidKeyView : nextValidKeyView
    if let linked, linked !== self { window.makeFirstResponder(linked); return }
    func collect(_ view: NSView) -> [LiteNativeBrightnessSlider] {
      if let slider = view as? LiteNativeBrightnessSlider { return slider.isEnabled ? [slider] : [] }
      return view.subviews.flatMap(collect)
    }
    let sliders = collect(root).sorted {
      let left = $0.convert($0.bounds, to: root).midY
      let right = $1.convert($1.bounds, to: root).midY
      return root.isFlipped ? left < right : left > right
    }
    guard sliders.count > 1, let index = sliders.firstIndex(where: { $0 === self }) else {
      window.makeFirstResponder(nil); return
    }
    let next = (index + (backward ? -1 : 1) + sliders.count) % sliders.count
    window.makeFirstResponder(sliders[next])
  }

  @discardableResult private func step(_ delta: Int) -> Bool {
    guard isEnabled, hasReading else { return false }
    cancelTracking()
    let next = min(100, max(0, Int(doubleValue.rounded()) + delta))
    doubleValue = Double(next)
    onDiscreteStep?()
    sendAction(action, to: target)
    return true
  }

  override func becomeFirstResponder() -> Bool { needsDisplay = true; return super.becomeFirstResponder() }
  override func resignFirstResponder() -> Bool {
    let resigned = super.resignFirstResponder()
    if resigned { cancelTracking() }
    needsDisplay = true
    return resigned
  }
}

private struct LiteFaderPalette {
  let channelFill: NSColor
  let channelStroke: NSColor
  let minorTick: NSColor
  let majorTick: NSColor
  let activeWake: NSColor
  let capBody: NSColor
  let capStroke: NSColor
  let dishTop: NSColor
  let dishBottom: NSColor
  let capHighlight: NSColor
  let indicator: NSColor
  let focusAccent: NSColor
  let restShadowAlpha: CGFloat
  let dragShadowAlpha: CGFloat

  static let dark = LiteFaderPalette(
    channelFill: NSColor(red: 25/255, green: 30/255, blue: 36/255, alpha: 1),
    channelStroke: NSColor.white.withAlphaComponent(0.10),
    minorTick: NSColor.white.withAlphaComponent(0.22),
    majorTick: NSColor.white.withAlphaComponent(0.36),
    activeWake: NSColor(red: 85/255, green: 217/255, blue: 1, alpha: 0.14),
    capBody: NSColor(red: 232/255, green: 228/255, blue: 220/255, alpha: 1),
    capStroke: NSColor(red: 119/255, green: 123/255, blue: 128/255, alpha: 1),
    dishTop: NSColor.black.withAlphaComponent(0.07),
    dishBottom: NSColor.white.withAlphaComponent(0.18),
    capHighlight: NSColor.white.withAlphaComponent(0.24),
    indicator: NSColor(red: 0, green: 97/255, blue: 133/255, alpha: 1),
    focusAccent: NSColor(red: 85/255, green: 217/255, blue: 1, alpha: 0.85),
    restShadowAlpha: 0.28,
    dragShadowAlpha: 0.36
  )

  static let light = LiteFaderPalette(
    channelFill: NSColor(red: 221/255, green: 227/255, blue: 232/255, alpha: 1),
    channelStroke: NSColor.black.withAlphaComponent(0.12),
    minorTick: NSColor.black.withAlphaComponent(0.20),
    majorTick: NSColor.black.withAlphaComponent(0.34),
    activeWake: NSColor(red: 0, green: 97/255, blue: 133/255, alpha: 0.12),
    capBody: NSColor(red: 247/255, green: 245/255, blue: 240/255, alpha: 1),
    capStroke: NSColor(red: 115/255, green: 124/255, blue: 132/255, alpha: 1),
    dishTop: NSColor.black.withAlphaComponent(0.05),
    dishBottom: NSColor.white.withAlphaComponent(0.45),
    capHighlight: NSColor.white.withAlphaComponent(0.65),
    indicator: NSColor(red: 0, green: 97/255, blue: 133/255, alpha: 1),
    focusAccent: NSColor(red: 0, green: 97/255, blue: 133/255, alpha: 0.85),
    restShadowAlpha: 0.16,
    dragShadowAlpha: 0.22
  )
}

private final class LiteBrightnessSliderCell: NSSliderCell {
  private var slider: LiteNativeBrightnessSlider? { controlView as? LiteNativeBrightnessSlider }

  private var palette: LiteFaderPalette {
    slider?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
      ? .dark : .light
  }

  override func drawBar(inside rect: NSRect, flipped: Bool) {
    guard let slider else { return }
    let palette = self.palette
    let bounds = slider.bounds
    let channel = BrightnessFaderGeometry.channelRect(inBounds: bounds)
    let radius = BrightnessFaderGeometry.channelCornerRadius
    let channelPath = NSBezierPath(
      roundedRect: channel.insetBy(dx: 0.5, dy: 0.5),
      xRadius: radius,
      yRadius: radius
    )

    palette.channelFill.setFill()
    channelPath.fill()

    // Clip wake and ticks cleanly inside the recessed channel.
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: channel, xRadius: radius, yRadius: radius).addClip()

    if slider.hasReading && slider.doubleValue > 0 {
      let wakeWidth = BrightnessFaderGeometry.centerX(
        forPercent: slider.doubleValue,
        inWidth: bounds.width
      )
      let wakeRect = NSRect(
        x: channel.minX,
        y: channel.minY,
        width: max(0, min(channel.width, wakeWidth)),
        height: channel.height
      )
      let wakeAlpha: CGFloat = slider.isEnabled ? 1 : 0.5
      palette.activeWake.withAlphaComponent(palette.activeWake.alphaComponent * wakeAlpha).setFill()
      wakeRect.fill()
    }

    let tickAlpha: CGFloat = slider.hasReading ? 1 : 0.35
    for tick in BrightnessFaderGeometry.ticks(inWidth: bounds.width) {
      let height: CGFloat = tick.isMajor ? 11 : 6
      let color = tick.isMajor ? palette.majorTick : palette.minorTick
      color.withAlphaComponent(color.alphaComponent * tickAlpha).setFill()
      NSRect(
        x: bounds.minX + tick.x - 0.5,
        y: channel.midY - height / 2,
        width: 1,
        height: height
      ).fill()
    }
    NSGraphicsContext.restoreGraphicsState()

    palette.channelStroke.setStroke()
    channelPath.lineWidth = 1
    channelPath.stroke()

    if slider.window?.firstResponder === slider, slider.window?.isKeyWindow == true {
      let ringHeight = BrightnessFaderGeometry.focusRingHeight
      let ringRect = NSRect(
        x: bounds.minX + 1,
        y: bounds.midY - ringHeight / 2,
        width: max(0, bounds.width - 2),
        height: ringHeight
      )
      palette.focusAccent.setStroke()
      let ring = NSBezierPath(
        roundedRect: ringRect,
        xRadius: BrightnessFaderGeometry.focusRingCornerRadius,
        yRadius: BrightnessFaderGeometry.focusRingCornerRadius
      )
      ring.lineWidth = 2
      ring.stroke()
    }
  }

  override func knobRect(flipped: Bool) -> NSRect {
    guard let slider else { return super.knobRect(flipped: flipped) }
    return BrightnessFaderGeometry.capRect(forPercent: slider.doubleValue, inBounds: slider.bounds)
  }

  override func drawKnob(_ rect: NSRect) {
    guard let slider, slider.hasReading else { return }
    let palette = self.palette
    let enabledAlpha: CGFloat = slider.isEnabled ? 1 : 0.55
    let radius = BrightnessFaderGeometry.capCornerRadius
    let capPath = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

    // Cap body with soft cast shadow downward regardless of coordinate flip.
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    let shadowAlpha = slider.trackingBrightness ? palette.dragShadowAlpha : palette.restShadowAlpha
    shadow.shadowColor = NSColor.black.withAlphaComponent(shadowAlpha * enabledAlpha)
    shadow.shadowOffset = NSSize(width: 0, height: slider.isFlipped ? 1 : -1)
    shadow.shadowBlurRadius = slider.trackingBrightness ? 3 : 2
    shadow.set()
    palette.capBody.withAlphaComponent(enabledAlpha).setFill()
    capPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Inner concave dish, pixel-aligned top specular lip, and border clipped inside the cap.
    NSGraphicsContext.saveGraphicsState()
    capPath.addClip()

    let dishRect = rect.insetBy(
      dx: BrightnessFaderGeometry.dishInset,
      dy: BrightnessFaderGeometry.dishInset
    )
    let dishPath = NSBezierPath(
      roundedRect: dishRect,
      xRadius: BrightnessFaderGeometry.dishCornerRadius,
      yRadius: BrightnessFaderGeometry.dishCornerRadius
    )
    if let dishGradient = NSGradient(
      starting: palette.dishTop.withAlphaComponent(palette.dishTop.alphaComponent * enabledAlpha),
      ending: palette.dishBottom.withAlphaComponent(palette.dishBottom.alphaComponent * enabledAlpha)
    ) {
      let topPoint = NSPoint(x: dishRect.midX, y: slider.isFlipped ? dishRect.minY : dishRect.maxY)
      let bottomPoint = NSPoint(x: dishRect.midX, y: slider.isFlipped ? dishRect.maxY : dishRect.minY)
      NSGraphicsContext.saveGraphicsState()
      dishPath.addClip()
      dishGradient.draw(from: topPoint, to: bottomPoint, options: [])
      NSGraphicsContext.restoreGraphicsState()
    }

    // 1 physical pixel inner specular highlight inset 1pt inside the outer border.
    let innerRect = rect.insetBy(dx: 1, dy: 1)
    let innerRadius = max(0, radius - 1)
    let innerPath = NSBezierPath(roundedRect: innerRect, xRadius: innerRadius, yRadius: innerRadius)
    let scale = max(1, slider.window?.backingScaleFactor ?? 2)
    let pixel = 1 / scale
    let highlightY = slider.isFlipped ? innerRect.minY : innerRect.maxY - pixel
    NSGraphicsContext.saveGraphicsState()
    innerPath.addClip()
    palette.capHighlight.withAlphaComponent(palette.capHighlight.alphaComponent * enabledAlpha).setFill()
    NSRect(x: innerRect.minX, y: highlightY, width: innerRect.width, height: pixel).fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.restoreGraphicsState()

    palette.capStroke.withAlphaComponent(enabledAlpha).setStroke()
    let borderPath = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: radius, yRadius: radius)
    borderPath.lineWidth = 1
    borderPath.stroke()

    let indicatorWidth = BrightnessFaderGeometry.indicatorWidth
    let indicatorHeight = BrightnessFaderGeometry.indicatorHeight
    let indicatorRect = NSRect(
      x: rect.midX - indicatorWidth / 2,
      y: rect.midY - indicatorHeight / 2,
      width: indicatorWidth,
      height: indicatorHeight
    )
    palette.indicator.withAlphaComponent(enabledAlpha).setFill()
    NSBezierPath(
      roundedRect: indicatorRect,
      xRadius: indicatorWidth / 2,
      yRadius: indicatorWidth / 2
    ).fill()
  }
}
