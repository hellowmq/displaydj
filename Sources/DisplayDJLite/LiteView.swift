import DisplayDJUI
import DisplayDJCore
import SwiftUI

struct LiteView: View {
  @ObservedObject var model: LiteModel
  let isPreview: Bool
  var previewRefreshDelayMilliseconds: Int = 0
  let quit: () -> Void
  let perform: (LiteDisplayRow) -> Void
  @State private var showsHelp = false
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .center) {
        VStack(alignment: .leading, spacing: 3) {
          Text(isPreview ? "模拟演示 · DisplayDJ Lite" : "DisplayDJ Lite")
            .font(.system(size: 13, weight: .semibold))
          Text(summary)
            .font(.system(size: 11))
            .foregroundStyle(model.quitRecoveryFailed ? LiteFeedbackColor.warning(for: colorScheme) : Color.secondary)
        }
        Spacer()
        RefreshFeedbackButton(isRefreshing: model.isRefreshingFromToolbar, isDisabled: model.isStructurallyBusy) {
          await model.refreshFromToolbar()
        }
      }
      .padding(.bottom, 12)

      if isPreview {
        VStack(alignment: .leading, spacing: 4) {
          Label("虚构示例 · 未读取本机设备", systemImage: "testtube.2")
          if previewRefreshDelayMilliseconds > 0 {
            Text("图标动画预览 · 模拟读取延迟 \(previewRefreshDelayMilliseconds)ms")
          }
        }.font(.caption).foregroundStyle(LiteFeedbackColor.warning(for: colorScheme)).padding(.bottom, 12)
      }
      if let error = model.error {
        Label(error, systemImage: "exclamationmark.triangle")
          .font(.callout).foregroundStyle(LiteFeedbackColor.warning(for: colorScheme))
          .fixedSize(horizontal: false, vertical: true).padding(.bottom, 12)
      }

      if model.rows.isEmpty && model.builtInDisplays.isEmpty {
        VStack(alignment: .leading, spacing: 10) {
          if model.isRefreshing || !model.hasLoaded { ProgressView().controlSize(.small) }
          else { Image(systemName: "display").foregroundStyle(.secondary) }
          Text(emptyMessage).font(.callout).foregroundStyle(.secondary)
          if model.hasLoaded && !model.isRefreshing && model.error == nil {
            Text("接上屏幕后刷新。这里显示可用屏幕和 Lite 保存的恢复入口。")
              .font(.system(size: 12)).foregroundStyle(.secondary)
          }
        }.padding(.vertical, 22)
      } else if model.rows.count + model.builtInDisplays.count <= 2 {
        displayRows
      } else {
        ScrollView { displayRows.padding(.trailing, 10) }.frame(height: 400)
      }

      Divider().padding(.top, 12)
      HStack(spacing: 16) {
        Button { showsHelp.toggle() } label: { Label("关于", systemImage: "info.circle") }
          .buttonStyle(.borderless).accessibilityLabel("关于 DisplayDJ Lite")
          .popover(isPresented: $showsHelp) {
            VStack(alignment: .leading, spacing: 10) {
              VStack(alignment: .leading, spacing: 2) {
                Text("DisplayDJ Lite").font(.headline)
                Text("版本 \(LiteIdentity.version)").font(.caption).foregroundStyle(.secondary)
              }
              Divider()
              VStack(alignment: .leading, spacing: 6) {
                if isPreview {
                  Text("当前为模拟演示，仅改动内存示例数据，关闭后重置。")
                } else {
                  Text("仅调节硬件亮度（内建背光 / 外屏 DDC）；需要软件调光请用完整版。")
                  Text("断开外屏不会关闭电源，退出前会提示恢复。")
                }
              }
              .font(.system(size: 12))
              .foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
              Divider()
              UpdateSectionView(manager: model.updateManager, compact: true)
              DiagnosticExportButton(product: .lite, version: LiteIdentity.version,
                store: FileDisplayConnectionRecordStore(fileURL: LiteIdentity.recordURL()), simulated: isPreview)
              if !isPreview {
                Link("恢复与卸载说明", destination: URL(string: "https://github.com/hellowmq/displaydj/blob/master/docs/LITE-RECOVERY.md")!)
                  .font(.system(size: 12))
              }
            }.padding(14).frame(width: 260, alignment: .leading)
          }
        Spacer()
        Button("退出", action: quit)
          .buttonStyle(LiteQuitButtonStyle())
          .disabled(model.isStructurallyBusy)
          .accessibilityLabel("退出 DisplayDJ Lite")
          .keyboardShortcut("q", modifiers: .command)
      }
      .font(.system(size: 12)).padding(.top, 10)
    }
    .padding(.horizontal, 14).padding(.vertical, 12).frame(width: 360)
  }

  private var summary: String {
    if model.isRestoringBeforeQuit { return "正在恢复外屏，全部确认后退出…" }
    if model.quitRecoveryFailed { return "恢复未完成，已取消退出" }
    guard model.hasLoaded else { return isPreview ? "正在载入模拟状态…" : "正在读取当前连接…" }
    if model.error != nil { return "连接状态暂未确认" }
    let online = model.rows.filter(\.isOnline).count
    let offline = model.rows.filter { !$0.isOnline && !$0.requiresRediscovery }.count
    let historical = model.rows.filter(\.requiresRediscovery).count
    let prefix = model.builtInDisplays.isEmpty ? "" : "\(model.builtInDisplays.count) 台内建屏 · "
    let current = prefix + (offline == 0 ? "\(online) 台外屏已连接" : "\(online) 台外屏在线 · \(offline) 台待恢复")
    return historical == 0 ? current : current + " · \(historical) 条未接入记录"
  }

  private var emptyMessage: String {
    if !model.hasLoaded || model.isRefreshing { return isPreview ? "正在载入模拟状态…" : "正在查找外接显示器…" }
    if model.error != nil { return "请刷新以重新确认列表。" }
    return isPreview ? "没有更多模拟示例" : "没有外接显示器"
  }

  private var displayRows: some View {
    VStack(spacing: 10) {
      if let brightness = model.brightness {
        ForEach(model.builtInDisplays, id: \.runtimeID) { display in
          Group {
            if let id = LiteIdentity.stableID(display.stableID) {
              LiteBrightnessControls(
                model: model,
                brightness: brightness,
                id: id,
                name: display.name,
                headerTitle: display.name,
                headerSystemImage: "laptopcomputer"
              )
            } else {
              VStack(alignment: .leading, spacing: 6) {
                Label(display.name, systemImage: "laptopcomputer").font(.system(size: 13, weight: .medium))
                Text("无法确认屏幕身份，请刷新后重试。").font(.system(size: 11)).foregroundStyle(.secondary)
              }
            }
          }
          .padding(12)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .fill(Color.primary.opacity(0.055))
          )
          .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.5)
          )
        }
      }
      ForEach(model.rows) { row in
        LiteDisplayRowView(model: model, row: row, isPreview: isPreview, perform: perform)
      }
    }
  }
}

/// Read-only refreshes briefly lock exit while records are checked. Keep this
/// quiet action visually stable instead of flashing its text on every read.
private struct LiteQuitButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.foregroundStyle(Color.secondary)
      .opacity(configuration.isPressed ? 0.55 : 1)
  }
}

private struct LiteDisplayRowView: View {
  @ObservedObject var model: LiteModel
  let row: LiteDisplayRow
  let isPreview: Bool
  let perform: (LiteDisplayRow) -> Void
  @Environment(\.colorScheme) private var colorScheme
  private var accent: Color { colorScheme == .dark ? .cyan : Color(red: 0, green: 0.38, blue: 0.52) }
  private var pending: Bool { model.busyID == row.id }
  private var failure: String? {
    if case .failed(let message) = model.feedback[row.id] { return message }
    return nil
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 10) {
        Image(systemName: "display")
          .font(.system(size: 16, weight: .regular))
          .foregroundStyle(row.isOnline ? Color.primary : Color.secondary)
          .frame(width: 24, height: 24)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text(row.name).font(.system(size: 13, weight: .medium)).lineLimit(2).help(row.name)
          HStack(spacing: 5) {
            Circle().fill(statusColor).frame(width: 5, height: 5).accessibilityHidden(true)
            Text((isPreview ? "模拟 · " : "") + statusText)
              .font(.system(size: 11)).foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          if model.rows.filter({ $0.name == row.name }).count > 1 {
            Text("屏幕编号 \(row.runtimeID)").font(.caption2).foregroundStyle(.secondary)
          }
        }
        Spacer(minLength: 4)
        Group {
          if row.action == .connected {
            actionButton.buttonStyle(.borderedProminent).tint(accent)
          } else {
            actionButton.buttonStyle(.bordered)
          }
        }
        .disabled(!model.hasFreshTopology || model.isStructurallyBusy || model.error != nil || row.refusal != nil)
        .accessibilityLabel("\(isPreview ? "模拟" : "")\(actionTitle) \(row.name)")
        .help(row.action == .disconnected ? "将这块屏幕从当前 Mac 的桌面中移除" : "恢复这块屏幕在当前 Mac 上的桌面连接")
      }
      if let explanation = row.refusal ?? failure {
        HStack(alignment: .top, spacing: 6) {
          Image(systemName: "exclamationmark.circle")
            .font(.system(size: 11))
            .foregroundStyle(failure == nil ? Color.secondary : LiteFeedbackColor.warning(for: colorScheme))
            .padding(.top, 1)
          Text((isPreview ? "模拟提示：" : "") + explanation)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      if row.isOnline, let id = row.stableID, let brightness = model.brightness {
        LiteBrightnessControls(model: model, brightness: brightness, id: id, name: row.name)
      }
    }
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .fill(Color.primary.opacity(0.055))
    )
    .overlay(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.5)
    )
  }

  private var actionButton: some View {
    Button { perform(row) } label: {
      HStack(spacing: 5) {
        if pending { ProgressView().controlSize(.mini) }
        Text((isPreview ? "模拟" : "") + actionTitle)
      }.font(.system(size: 12, weight: .medium)).frame(width: isPreview ? 94 : 78, height: 22)
    }
  }

  private var statusColor: Color {
    if pending { return LiteFeedbackColor.warning(for: colorScheme) }
    if failure != nil || row.refusal != nil { return .secondary }
    return row.isOnline ? .green : .secondary
  }

  private var statusText: String {
    if pending { return row.action == .connected ? "正在连接…" : "正在断开…" }
    if row.requiresRediscovery { return "未接入" }
    return row.isOnline ? "已连接" : "已断开"
  }

  private var actionTitle: String {
    if pending { return "处理中" }
    if row.requiresRediscovery { return "待接入" }
    if row.action == .connected {
      if row.isOnline { return "确认恢复" }
      return failure == nil ? "重新连接" : "重试连接"
    }
    return failure == nil ? "断开" : "重试断开"
  }
}

enum LiteFeedbackColor {
  static func warning(for scheme: ColorScheme) -> Color {
    scheme == .dark ? .orange : Color(red: 146.0 / 255, green: 70.0 / 255, blue: 0)
  }
}
