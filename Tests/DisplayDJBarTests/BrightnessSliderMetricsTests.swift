import CoreGraphics
import Testing

@testable import DisplayDJBar

/// Geometry contract for the 70% A + 30% E precision hard-candy brightness fader.
@Suite("Brightness slider geometry")
struct BrightnessSliderMetricsTests {

  @Test("The recessed channel sits in the reviewed fader band")
  func trackIsInPrecisionFaderBand() {
    #expect(BrightnessSliderMetrics.trackHeight >= 24)
    #expect(BrightnessSliderMetrics.trackHeight <= 28)
  }

  @Test("The pointer's row meets the minimum target height and encloses the channel")
  func hitRowMeetsTheMinimumTarget() {
    #expect(BrightnessSliderMetrics.hitHeight >= 28)
    #expect(BrightnessSliderMetrics.hitHeight > BrightnessSliderMetrics.trackHeight)
  }

  @Test("The fader cap fits inside the recessed channel and the row")
  func capFitsInsideChannelAndRow() {
    #expect(BrightnessSliderMetrics.capHeight < BrightnessSliderMetrics.trackHeight)
    #expect(BrightnessSliderMetrics.capHeight <= BrightnessSliderMetrics.hitHeight)
    #expect(BrightnessSliderMetrics.capWidth < BrightnessSliderMetrics.capHeight)
  }

  @Test("Endpoint inset keeps the entire cap inside the horizontal bounds")
  func endpointInsetContainsCap() {
    #expect(BrightnessSliderMetrics.endpointInset >= BrightnessSliderMetrics.capWidth / 2)
  }

  @Test("The focus ring fits inside the row, so keyboard focus is never clipped")
  func focusRingFitsInItsRow() {
    #expect(BrightnessSliderMetrics.focusRingHeight > BrightnessSliderMetrics.trackHeight)
    #expect(BrightnessSliderMetrics.focusRingHeight <= BrightnessSliderMetrics.hitHeight)
  }
}
