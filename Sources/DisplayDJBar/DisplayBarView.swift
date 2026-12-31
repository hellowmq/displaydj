import DisplayDJCore
import DisplayDJUI
import SwiftUI

struct DisplayBarView: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @ObservedObject var controller: DisplayBarController
  @State private var isEditing = false
  @State private var contentHeight: CGFloat = 0
  @State private var footerHeight: CGFloat = 120
  @State private var hoveredFooterRow: String?
  @FocusState private var moreIsFocused: Bool

  var body: some View {
    VStack(spacing: 0) {
      topBar
      if controller.isInteractionPreview {
        VStack(alignment: .leading, spacing: 4) {
          Text("模拟演示 · 虚构显示器，操作只改变内存数据")
          if controller.previewRefreshDelayMilliseconds > 0 {
            Text("图标动画预览 · 模拟读取延迟 \(controller.previewRefreshDelayMilliseconds)ms")
          }
        }.font(.system(size: 11)).foregroundStyle(.orange).padding(.bottom, 8)
      }
      ScrollView {
        VStack(spacing: 10) {
          if controller.displays.isEmpty { emptyState }
          ForEach(controller.displays, id: \.selectionKey) { display in
            DisplayCard(display: display, controller: controller, isEditing: isEditing)
              .reordering(when: isEditing, display: display, controller: controller)
          }
          if !controller.disconnectedDisplays.isEmpty {
            DisconnectedDisplaySection(records: controller.disconnectedDisplays,
              notice: controller.connectionNotice, controller: controller)
          }
          if let failure = controller.failures.topology {
            FailureBanner(failure: failure, controller: controller)
          }
          if let notice = controller.connectionNotice,
             !controller.displays.contains(where: { $0.selectionKey == notice.id }),
             !controller.disconnectedDisplays.contains(where: { DisplayConnectionList.key(for: $0) == notice.id }) {
            ConnectionNoticeRow(notice: notice)
          }
          if controller.quitRecoveryFailed {
            Text("恢复未完成，已取消退出。记录仍保留，请处理对应提示后重试。")
              .font(.system(size: 12)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
          }
          if let error = controller.connectionRecordError {
            Label(error, systemImage: "exclamationmark.triangle")
              .font(.system(size: 12)).foregroundStyle(.orange)
              .fixedSize(horizontal: false, vertical: true)
          }
        }.measuringHeight(into: $contentHeight)
      }
      .frame(height: DisplayCardsViewport.height(contentHeight: contentHeight,
        availableHeight: controller.panelAvailableHeight, chromeHeight: footerHeight + 74))
      footer.measuringHeight(into: $footerHeight)
    }
    .padding(.horizontal, 14).padding(.vertical, 12).frame(width: 336)
  }

  private var topBar: some View {
    HStack(spacing: 4) {
      Text(isEditing ? "整理显示器" : "DisplayDJ")
        .font(.system(size: 13, weight: .semibold))
      Spacer()
      if isEditing {
        Button("恢复物理顺序") { controller.resetOrderToPhysical() }
          .font(.system(size: 11)).buttonStyle(.borderless)
        Button("完成") { finishEditing() }.buttonStyle(.borderless)
      } else {
        RefreshFeedbackButton(isRefreshing: controller.isRefreshingFromToolbar,
          isDisabled: controller.isVisuallyBusyForControls) {
          await controller.refreshFromToolbar()
        }
        Menu {
          Button("整理显示器") {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { isEditing = true }
          }.disabled(controller.displays.isEmpty || controller.isVisuallyBusyForControls)
          Button("操作偏好…") { controller.showDisplayTools(section: .preferences) }
          Button("检查更新…") {
            controller.showDisplayTools(section: .preferences)
            Task { await controller.updateManager.checkForUpdates(isManual: true) }
          }
          Divider()
          Button("退出 DisplayDJ") { NSApplication.shared.terminate(nil) }
            .disabled(controller.isVisuallyBusyForControls)
        } label: {
          Image(systemName: "ellipsis")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: 26, height: 26)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .focusable().focused($moreIsFocused).accessibilityLabel("更多操作")
      }
    }.padding(.top, 2).padding(.bottom, 10)
  }

  private var footer: some View {
    VStack(alignment: .leading, spacing: 6) {
      Divider().padding(.top, 10).padding(.bottom, 2)
      if controller.displays.count > 1 {
        VStack(alignment: .leading, spacing: 4) {
          Toggle("同步调节亮度", isOn: Binding(
            get: { controller.isBrightnessSyncEnabled },
            set: { enabled in Task { await controller.setBrightnessSyncEnabled(enabled) } }))
            .toggleStyle(.switch).controlSize(.mini)
            .disabled(controller.isPreparingBrightnessSync || controller.isChangingConnection || controller.isRestoringConnections || isEditing)
          if controller.isPreparingBrightnessSync {
            Text("正在检查各屏亮度").font(.system(size: 11)).foregroundStyle(.secondary)
          }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
      }
      if controller.brightnessSyncResults.values.contains(false) {
        Text("部分屏幕未完成，请查看对应提示").foregroundStyle(.orange)
          .font(.system(size: 11)).fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 6)
      }
      if let title = controller.keyboardSummary {
        Button { controller.showDisplayTools(section: .preferences) } label: {
          HStack(spacing: 8) {
            Image(systemName: "keyboard")
              .font(.system(size: 12))
              .foregroundStyle(.secondary)
              .frame(width: 16)
            VStack(alignment: .leading, spacing: 2) {
              Text(title)
              Text("操作偏好").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
              .font(.system(size: 10, weight: .semibold))
              .foregroundStyle(.tertiary)
          }
          .padding(.horizontal, 8)
          .padding(.vertical, 6)
          .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
              .fill(hoveredFooterRow == "preferences" ? Color.primary.opacity(0.06) : Color.clear)
          )
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in hoveredFooterRow = hovering ? "preferences" : (hoveredFooterRow == "preferences" ? nil : hoveredFooterRow) }
        .accessibilityLabel("\(title)，操作偏好")
      }
      Button { controller.showDisplayTools(section: .display) } label: {
        HStack(spacing: 8) {
          Image(systemName: "slider.horizontal.3")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .frame(width: 16)
          Text("显示设置…")
          Spacer()
          Image(systemName: "chevron.right")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(hoveredFooterRow == "settings" ? Color.primary.opacity(0.06) : Color.clear)
        )
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .onHover { hovering in hoveredFooterRow = hovering ? "settings" : (hoveredFooterRow == "settings" ? nil : hoveredFooterRow) }
      if controller.isRestoringConnections {
        Label("正在恢复外屏，确认后退出…", systemImage: "arrow.triangle.2.circlepath")
          .foregroundStyle(.secondary)
          .padding(.horizontal, 8)
      }
    }.font(.system(size: 12))
  }

  private var emptyState: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label("未检测到可控制的显示器", systemImage: "display")
      Text("连接显示器后刷新；恢复记录会单独保留。")
    }.font(.system(size: 12)).foregroundStyle(.secondary).padding(.vertical, 20)
  }

  private func finishEditing() {
    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { isEditing = false }
    Task { @MainActor in await Task.yield(); moreIsFocused = true }
  }
}
