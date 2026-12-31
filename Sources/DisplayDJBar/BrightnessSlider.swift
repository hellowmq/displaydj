import DisplayDJUI
import SwiftUI

/// Precision hard-candy brightness fader rendered with a recessed channel and sculpted cap.
///
/// Because it is a custom layered track plus a `DragGesture` rather than a real `Slider`, it
/// declares its own accessibility role, value and adjustable action, and accepts keyboard focus
/// and arrow keys itself.
struct BrightnessSlider: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.displayScale) private var displayScale
  @Binding var value: Double
  let isEnabled: Bool
  /// Whether `value` reflects a brightness the hardware actually reported.
  let hasReading: Bool
  @Binding var isDragging: Bool
  /// Fires continuously during a drag so the hardware can start converging before
  /// the finger lifts — MonitorControl-style real-time following.
  var onDragChanged: ((Int) -> Void)?
  let onCommit: (Int) -> Void

  @State private var dragValue: Double = 0
  @State private var dragGrabOffset: CGFloat = 0
  @State private var lastPublishedDragValue: Int?
  @FocusState private var isFocused: Bool

  private typealias Metrics = BrightnessSliderMetrics

  private var palette: FaderPalette {
    colorScheme == .dark ? .dark : .light
  }

  private var trackState: SliderTrack {
    SliderTrack.resolve(
      isDragging: isDragging,
      dragValue: dragValue,
      value: value,
      hasReading: hasReading
    )
  }

  private var steppableValue: Int? {
    trackState.steppableValue
  }

  private var stepState: SliderStep {
    SliderStep.resolve(isEnabled: isEnabled, currentValue: steppableValue)
  }

  /// Direct manipulation follows the pointer without spring lag or overshoot.
  private var valueAnimation: Animation? {
    reduceMotion || isDragging ? nil : .easeOut(duration: 0.12)
  }

  var body: some View {
    track
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(BrightnessAccessibility.sliderLabel)
      .accessibilityValue(BrightnessAccessibility.valueDescription(for: steppableValue))
      .accessibilityHint(BrightnessAccessibility.sliderHint(for: stepState))
      .accessibilityAdjustableAction { direction in
        switch direction {
        case .increment:
          adjust(by: BrightnessAccessibility.step)
        case .decrement:
          adjust(by: -BrightnessAccessibility.step)
        @unknown default:
          break
        }
      }
      .focusable(isEnabled)
      .focused($isFocused)
      .onMoveCommand { direction in
        guard let delta = BrightnessAccessibility.delta(for: direction) else { return }
        adjust(by: delta)
      }
  }

  // MARK: - Track

  private var track: some View {
    GeometryReader { geometry in
      let width = geometry.size.width
      let pixel = 1 / max(1, displayScale)
      ZStack(alignment: .leading) {
        channelFill(width: width)
        activeWake(width: width)
        channelTicksAndBorder(width: width)
        faderCap(width: width, pixel: pixel)
      }
      .frame(width: width, height: geometry.size.height)
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { gesture in
            guard isEnabled else { return }
            if !isDragging {
              isDragging = true
              dragValue = value
              dragGrabOffset = BrightnessFaderGeometry.grabOffset(
                pointerX: gesture.startLocation.x,
                currentPercent: value,
                inWidth: width
              )
              lastPublishedDragValue = nil
              NSHapticFeedbackManager.defaultPerformer.perform(
                .levelChange, performanceTime: .now
              )
            }
            let tracked = SliderDrag.track(
              atX: gesture.location.x,
              width: width,
              grabOffset: dragGrabOffset
            )
            dragValue = tracked.value
            value = tracked.value
            if lastPublishedDragValue != tracked.published {
              lastPublishedDragValue = tracked.published
              onDragChanged?(tracked.published)
            }
          }
          .onEnded { gesture in
            guard isDragging else { return }
            let tracked = SliderDrag.track(
              atX: gesture.location.x,
              width: width,
              grabOffset: dragGrabOffset
            )
            let settled = SliderDrag.settle(dragValue: tracked.value)
            dragValue = settled.value
            value = settled.value
            dragGrabOffset = 0
            lastPublishedDragValue = nil
            isDragging = false
            onCommit(settled.committed)
          }
      )
    }
    .frame(height: Metrics.hitHeight)
    .overlay(alignment: .center) { focusRing }
    .onChange(of: value) { newValue in
      if !isDragging { dragValue = newValue }
    }
    .onChange(of: isEnabled) { enabled in
      if !enabled {
        isDragging = false
        dragGrabOffset = 0
      }
    }
    .onDisappear {
      isDragging = false
      dragGrabOffset = 0
    }
  }

  private func channelFill(width: CGFloat) -> some View {
    RoundedRectangle(cornerRadius: Metrics.channelCornerRadius, style: .continuous)
      .fill(palette.channelFill)
      .frame(width: width, height: Metrics.trackHeight)
      .allowsHitTesting(false)
  }

  private func channelTicksAndBorder(width: CGFloat) -> some View {
    let channelShape = RoundedRectangle(cornerRadius: Metrics.channelCornerRadius, style: .continuous)
    return Canvas { context, size in
      let midY = size.height / 2
      let tickOpacity = hasReading ? 1.0 : 0.35
      for tick in BrightnessFaderGeometry.ticks(inWidth: size.width) {
        let height: CGFloat = tick.isMajor ? 11 : 6
        let rect = CGRect(x: tick.x - 0.5, y: midY - height / 2, width: 1, height: height)
        let color = (tick.isMajor ? palette.majorTick : palette.minorTick).opacity(tickOpacity)
        context.fill(Path(rect), with: .color(color))
      }
    }
    .frame(width: width, height: Metrics.trackHeight)
    .overlay {
      channelShape.strokeBorder(palette.channelStroke, lineWidth: 1)
    }
    .allowsHitTesting(false)
  }

  @ViewBuilder
  private func activeWake(width: CGFloat) -> some View {
    if trackState.showsThumb && trackState.fillRatio > 0 {
      let wakeWidth = max(
        0,
        min(
          width,
          BrightnessFaderGeometry.centerX(forPercent: trackState.fillRatio * 100, inWidth: width)
        )
      )
      Rectangle()
        .fill(palette.activeWake.opacity(isEnabled ? 1 : 0.5))
        .frame(width: wakeWidth, height: Metrics.trackHeight)
        .frame(width: width, height: Metrics.trackHeight, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.channelCornerRadius, style: .continuous))
        .allowsHitTesting(false)
        .animation(valueAnimation, value: trackState.fillRatio)
    }
  }

  /// The sculpted PBT hard-candy cap, drawn only when there is a position for it to claim.
  @ViewBuilder
  private func faderCap(width: CGFloat, pixel: CGFloat) -> some View {
    if trackState.showsThumb {
      let capShape = RoundedRectangle(cornerRadius: Metrics.capCornerRadius, style: .continuous)
      let dishShape = RoundedRectangle(cornerRadius: Metrics.dishCornerRadius, style: .continuous)
      let centerX = BrightnessFaderGeometry.centerX(
        forPercent: trackState.fillRatio * 100,
        inWidth: width
      )
      let offsetX = max(0, min(max(0, width - Metrics.capWidth), centerX - Metrics.capWidth / 2))

      ZStack {
        capShape
          .fill(palette.capBody)

        dishShape
          .fill(
            LinearGradient(
              colors: [palette.dishTop, palette.dishBottom],
              startPoint: .top,
              endPoint: .bottom
            )
          )
          .padding(Metrics.dishInset)

        // 1 physical pixel inner specular highlight inset 1pt inside the outer border.
        let innerCapShape = RoundedRectangle(
          cornerRadius: max(0, Metrics.capCornerRadius - 1),
          style: .continuous
        )
        VStack(spacing: 0) {
          Rectangle()
            .fill(palette.capHighlight)
            .frame(height: pixel)
          Spacer(minLength: 0)
        }
        .padding(1)
        .clipShape(innerCapShape)

        capShape
          .strokeBorder(palette.capStroke, lineWidth: 1)

        RoundedRectangle(cornerRadius: Metrics.indicatorWidth / 2, style: .continuous)
          .fill(palette.indicator)
          .frame(width: Metrics.indicatorWidth, height: Metrics.indicatorHeight)
      }
      .frame(width: Metrics.capWidth, height: Metrics.capHeight)
      .opacity(isEnabled ? 1 : 0.55)
      .shadow(
        color: Color.black.opacity(isDragging ? palette.dragShadowOpacity : palette.restShadowOpacity),
        radius: isDragging ? 3 : 2,
        x: 0,
        y: 1
      )
      .offset(x: offsetX)
      .allowsHitTesting(false)
      .animation(valueAnimation, value: trackState.fillRatio)
    }
  }

  /// Keyboard focus has to be visible, otherwise arrow-key control is undiscoverable.
  @ViewBuilder
  private var focusRing: some View {
    if isFocused {
      RoundedRectangle(cornerRadius: Metrics.focusRingCornerRadius, style: .continuous)
        .strokeBorder(DisplayDJBrandColor.controlAccent.opacity(0.85), lineWidth: 2)
        .frame(height: Metrics.focusRingHeight)
    }
  }

  // MARK: - Value math

  private func adjust(by delta: Int) {
    guard case .apply(let current) = stepState else { return }
    let next = BrightnessAccessibility.adjusted(current, by: delta)
    guard next != current else { return }
    value = Double(next)
    dragValue = Double(next)
    onCommit(next)
  }
}

private struct FaderPalette {
  let channelFill: Color
  let channelStroke: Color
  let minorTick: Color
  let majorTick: Color
  let activeWake: Color
  let capBody: Color
  let capStroke: Color
  let dishTop: Color
  let dishBottom: Color
  let capHighlight: Color
  let indicator: Color
  let restShadowOpacity: Double
  let dragShadowOpacity: Double

  static let dark = FaderPalette(
    channelFill: Color(red: 25/255, green: 30/255, blue: 36/255),
    channelStroke: Color.white.opacity(0.10),
    minorTick: Color.white.opacity(0.22),
    majorTick: Color.white.opacity(0.36),
    activeWake: Color(red: 85/255, green: 217/255, blue: 1).opacity(0.14),
    capBody: Color(red: 232/255, green: 228/255, blue: 220/255),
    capStroke: Color(red: 119/255, green: 123/255, blue: 128/255),
    dishTop: Color.black.opacity(0.07),
    dishBottom: Color.white.opacity(0.18),
    capHighlight: Color.white.opacity(0.24),
    indicator: Color(red: 0, green: 97/255, blue: 133/255),
    restShadowOpacity: 0.28,
    dragShadowOpacity: 0.36
  )

  static let light = FaderPalette(
    channelFill: Color(red: 221/255, green: 227/255, blue: 232/255),
    channelStroke: Color.black.opacity(0.12),
    minorTick: Color.black.opacity(0.20),
    majorTick: Color.black.opacity(0.34),
    activeWake: Color(red: 0, green: 97/255, blue: 133/255).opacity(0.12),
    capBody: Color(red: 247/255, green: 245/255, blue: 240/255),
    capStroke: Color(red: 115/255, green: 124/255, blue: 132/255),
    dishTop: Color.black.opacity(0.05),
    dishBottom: Color.white.opacity(0.45),
    capHighlight: Color.white.opacity(0.65),
    indicator: Color(red: 0, green: 97/255, blue: 133/255),
    restShadowOpacity: 0.16,
    dragShadowOpacity: 0.22
  )
}
