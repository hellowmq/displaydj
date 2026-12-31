import SwiftUI

/// One failure, phrased for the user, with the action it offers.
///
/// Shared by the topology row and by every card so a display-specific error is drawn in the
/// same shape as a global one — and, more importantly, so it can be drawn *next to the
/// display it is about* instead of in one anonymous strip at the bottom.
///
/// Moved out of `DisplayBarView.swift` when that file reached the 400-line limit. Migrating a
/// whole unit rather than compressing the comments follows the precedent set by the
/// `+Polling` / `+Write` / `+Recovery` / `+Prune` / `+StatusItem` splits: this view has two
/// consumers and no dependency on the card's private state, so it stands on its own.
struct FailureBanner: View {
  let failure: BrightnessFailure
  @ObservedObject var controller: DisplayBarController
  var onOpenSoftwareDimming: (() -> Void)? = nil

  var body: some View {
    HStack(alignment: .top, spacing: 7) {
      Image(systemName: "exclamationmark.triangle.fill")
        .font(.system(size: 11))
        .foregroundStyle(.orange)
        .padding(.top, 2)
        .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: 4) {
        Text(failure.summary)
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(.primary)
        Text(failure.suggestion)
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
          .lineSpacing(1.5)
        if controller.recoveryActionTitle(for: failure) != nil || onOpenSoftwareDimming != nil {
          HStack(spacing: 8) {
            if let title = controller.recoveryActionTitle(for: failure) {
              Button {
                Task { await controller.recover(from: failure) }
              } label: {
                Text(title)
                  .font(.system(size: 11, weight: .medium))
                  .foregroundStyle(.primary)
                  .padding(.horizontal, 8)
                  .padding(.vertical, 4)
                  .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                      .fill(Color.primary.opacity(0.08))
                  )
              }
              .buttonStyle(.plain)
              .disabled(controller.isVisuallyBusyForControls)
              .accessibilityLabel(BrightnessAccessibility.recoveryLabel(title))
            }
            if let onOpenSoftwareDimming {
              Button(action: onOpenSoftwareDimming) {
                Text("软件调光…")
                  .font(.system(size: 11, weight: .medium))
                  .foregroundStyle(DisplayDJBrandColor.controlAccent)
                  .padding(.horizontal, 8)
                  .padding(.vertical, 4)
                  .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                      .fill(DisplayDJBrandColor.controlAccent.opacity(0.12))
                  )
              }
              .buttonStyle(.plain)
              .accessibilityLabel("打开软件调光设置")
            }
          }
          .padding(.top, 2)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 8)
    .background(
      RoundedRectangle(cornerRadius: 9, style: .continuous)
        .fill(Color.orange.opacity(0.07))
    )
    .overlay(
      RoundedRectangle(cornerRadius: 9, style: .continuous)
        .strokeBorder(Color.orange.opacity(0.20), lineWidth: 0.5)
    )
    .help(failure.technicalDetail ?? failure.summary)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(BrightnessAccessibility.errorLabel(failure.spokenDescription))
  }
}
