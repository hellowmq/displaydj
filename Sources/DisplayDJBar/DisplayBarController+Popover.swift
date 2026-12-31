import AppKit
import DisplayDJUI
import SwiftUI

extension DisplayBarController {
  // MARK: - Setup

  func setup() {
    statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    if let button = statusItem.button {
      button.image = DisplayDJStatusIcon.make(
        accessibilityDescription: BrightnessAccessibility.statusItemName
      )
      button.action = #selector(togglePopover)
      button.target = self
      button.toolTip = "DisplayDJ — 显示器与 Agent 控制"
    }
    // Applied here too, not only from the sink: the sink fires on its inputs, and the item is
    // already on screen before any of them has moved. The image's own description does not
    // cover it — `NSButton` keeps that only while the title is empty, which is exactly the
    // no-reading state, so the item would announce a brightness it does not have and then
    // fall silent about the app the moment one arrives.
    updateStatusItemTitle()

    let popover = NSPopover()
    popover.animates = false
    popover.behavior = .transient
    popover.delegate = self
    let content = NSHostingController(rootView: DisplayBarView(controller: self))
    // A popover resizes itself from its content view controller's `preferredContentSize`, and
    // this is what keeps that value in step with the SwiftUI layout. Stated rather than left to
    // the default because the popover is shown before the topology is known — the cards arrive
    // after the window already exists, and a window that does not follow its content is the
    // whole of the "first open is clipped" defect.
    content.sizingOptions = [.preferredContentSize]
    popover.contentViewController = content
    self.popover = popover

    // The wheel is the other thing the menu bar item answers to, and it needs no popover.
    installScrollWheelMonitor()

    // Brightness hotkeys are opt-in. Nothing observes the keyboard until the user
    // enables them, so ⌘= / ⌘- keep their meaning in every other app.
    if !isInteractionPreview {
    hotkeys.activateStoredPreference()
    hotkeysEnabled = hotkeys.isEnabled
    keyboardFeedbackPresenter = { [weak self] in self?.brightnessHUD.show($0) }
    mediaKeys.activateStoredPreference()
    mediaKeysEnabled = mediaKeys.isEnabled
    refreshAccessibilityPermission()
    }
    applicationActivationObserver = NotificationCenter.default.addObserver(
      forName: NSApplication.didBecomeActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor [weak self] in self?.refreshAccessibilityPermission() }
    }

    // Polling is started only when the popover becomes visible (see NSPopoverDelegate).

    observeStatusItemInputs()
    for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
      let observer = NSWorkspace.shared.notificationCenter.addObserver(
        forName: name, object: nil, queue: .main
      ) { [weak self] _ in
        Task { @MainActor [weak self] in self?.invalidateBrightnessAfterWake() }
      }
      wakeObservers.append(observer)
    }
    if !isInteractionPreview { startConnectionAutoRelease() }
    // Whether disconnecting is possible at all is settled here rather than on
    // first use: it never changes while the app runs, and discovering it late
    // would leave the control looking available until the first tap failed.
    connectionSupported = isInteractionPreview || probeConnectionSupport()
    refreshDisconnectedDisplays()
    loadPreferences()
    screenParametersObserver = NotificationCenter.default.addObserver(
      forName: NSApplication.didChangeScreenParametersNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor [weak self] in self?.scheduleTopologyRescan() }
    }
    // Populate the status item before the first open when discovery is ready.
    // A temporarily empty result is retried while the popover is visible.
    Task { await scanAndRefresh() }
    if !isInteractionPreview {
      Task { [weak self] in
        await self?.updateManager.checkForUpdates(isManual: false)
      }
    }
  }

  func scheduleTopologyRescan() {
    invalidateBrightnessAfterWake()
    wakeRefreshTask?.cancel()
    topologyRefreshTask?.cancel()
    topologyRefreshTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(400))
      guard !Task.isCancelled, let self else { return }
      await self.scanAndRefresh()
    }
  }

  /// Explicit review window; normal startup remains a menu-bar application.
  func showPanelWindow() {
    let content = NSHostingController(rootView: DisplayBarView(controller: self))
    content.sizingOptions = [.preferredContentSize]
    let window = NSWindow(contentViewController: content)
    window.title = isInteractionPreview ? "DisplayDJ · 模拟演示" : "DisplayDJ"
    window.styleMask = [.titled, .closable]
    window.isReleasedWhenClosed = false
    window.delegate = NSApp.delegate as? any NSWindowDelegate
    panelWindow = window
    window.center(); window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    popoverDidShow(Notification(name: NSPopover.didShowNotification))
  }

  // MARK: - Popover

  @objc private func togglePopover() {
    guard let popover else { return }
    if popover.isShown {
      closePopoverAnimated(auto: false)
    } else if popoverDismissal.shouldSuppressToggleOpen() {
      return
    } else if let button = statusItem.button {
      popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
      NSApp.activate(ignoringOtherApps: true)
      popover.contentViewController?.view.window?.makeKey()
      PopoverScaleAnimator.animateIn(popover: popover, button: button)
      startPopoverDismissal(popover: popover, button: button)
    }
  }

  func startPopoverDismissal(popover: NSPopover, button: NSStatusBarButton) {
    popoverDismissal.start(popover: popover, button: button) { [weak self] in
      self?.performAnimatedPopoverClose()
    }
  }

  private func closePopoverAnimated(auto: Bool = false) {
    popoverDismissal.requestDismiss(auto: auto) { [weak self] in
      self?.performAnimatedPopoverClose()
    }
  }

  private func performAnimatedPopoverClose() {
    guard let popover, popover.isShown, let button = statusItem.button else {
      closePopover()
      return
    }
    let token = popoverDismissal.sessionToken
    PopoverScaleAnimator.animateOut(popover: popover, button: button) { [weak self] in
      guard let self, self.popoverDismissal.matches(token) else { return }
      self.closePopover()
    }
  }

  private func closePopover() {
    popoverDismissal.stop()
    popover?.performClose(nil)
  }
}
