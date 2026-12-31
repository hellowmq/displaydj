import AppKit
import Foundation

/// Pure dismissal decisions for menu-bar popovers across displays, apps, and spaces.
public enum PopoverDismissalPolicy {
  /// Returns `true` when a click outside the app should dismiss the popover.
  /// Points inside the popover window or its owning status item button are ignored.
  public static func shouldDismissOnOutsideClick(
    mouseLocation: CGPoint,
    popoverFrame: CGRect?,
    statusButtonFrame: CGRect?
  ) -> Bool {
    if let popoverFrame, popoverFrame.contains(mouseLocation) {
      return false
    }
    if let statusButtonFrame, statusButtonFrame.contains(mouseLocation) {
      return false
    }
    return true
  }

  /// Returns `true` when the popover window losing key status should dismiss it.
  public static func shouldDismissOnKeyResign(
    appIsActive: Bool,
    keyWindowIsPopoverOrChild: Bool,
    hasVisibleChildWindow: Bool,
    mouseDownInStatusButton: Bool
  ) -> Bool {
    if mouseDownInStatusButton {
      return false
    }
    if !appIsActive {
      return true
    }
    if keyWindowIsPopoverOrChild {
      return false
    }
    if hasVisibleChildWindow {
      return false
    }
    return true
  }

  /// Returns `true` when a different application becomes active.
  public static func shouldDismissOnAppActivation(
    activatedPID: Int32,
    currentPID: Int32
  ) -> Bool {
    activatedPID != currentPID
  }

  /// Suppresses reopening immediately after an automatic dismissal to avoid bounce-reopen
  /// when clicking the status bar button while the popover is dismissing.
  public static func shouldSuppressReopen(
    nowUptime: TimeInterval,
    lastAutoDismissUptime: TimeInterval?,
    window: TimeInterval = 0.25
  ) -> Bool {
    guard let lastAutoDismissUptime else { return false }
    let elapsed = nowUptime - lastAutoDismissUptime
    return elapsed >= 0 && elapsed < window
  }
}

/// Manages temporary observers while a menu-bar popover is open so it dismisses reliably
/// across multi-display window switches, Control Center/Volume popups, `⌘Tab`, and Space changes,
/// while preserving nested child popovers and suppressing bounce-reopen on the status bar icon.
@MainActor
public final class PopoverDismissalCoordinator {
  public private(set) var isClosing = false
  public private(set) var lastAutoDismissUptime: TimeInterval?
  public private(set) var sessionToken: UInt64 = 0

  nonisolated(unsafe) private var eventMonitors: [Any] = []
  nonisolated(unsafe) private var notificationObservers: [NSObjectProtocol] = []
  nonisolated(unsafe) private var workspaceObservers: [NSObjectProtocol] = []

  private weak var trackedPopoverWindow: NSWindow?
  private weak var trackedStatusButton: NSStatusBarButton?
  private var onDismiss: (@MainActor () -> Void)?
  private var isTrackingMenu = false

  public init() {}

  /// Returns `true` when `token` still matches the active popover open session.
  public func matches(_ token: UInt64) -> Bool {
    sessionToken == token
  }

  /// Installs dismissal monitors and observers for the currently presented popover.
  public func start(
    popover: NSPopover,
    button: NSStatusBarButton?,
    onDismiss: @escaping @MainActor () -> Void
  ) {
    stop()
    sessionToken &+= 1
    isClosing = false
    isTrackingMenu = false
    self.trackedStatusButton = button
    self.onDismiss = onDismiss

    let popoverWindow = popover.contentViewController?.view.window
    self.trackedPopoverWindow = popoverWindow

    if let monitor = NSEvent.addGlobalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown],
      handler: { [weak self] _ in
        Task { @MainActor [weak self] in
          self?.handleGlobalMouseDown()
        }
      }
    ) {
      eventMonitors.append(monitor)
    }

    if let popoverWindow {
      let resignKeyObserver = NotificationCenter.default.addObserver(
        forName: NSWindow.didResignKeyNotification,
        object: popoverWindow,
        queue: .main
      ) { [weak self, weak popoverWindow] _ in
        DispatchQueue.main.async { [weak self, weak popoverWindow] in
          MainActor.assumeIsolated {
            guard let self, let popoverWindow else { return }
            self.handleDidResignKey(popoverWindow: popoverWindow)
          }
        }
      }
      notificationObservers.append(resignKeyObserver)
    }

    let resignActiveObserver = NotificationCenter.default.addObserver(
      forName: NSApplication.didResignActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor [weak self] in
        self?.handleDidResignActive()
      }
    }
    notificationObservers.append(resignActiveObserver)

    let menuBeginObserver = NotificationCenter.default.addObserver(
      forName: NSMenu.didBeginTrackingNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor [weak self] in
        self?.isTrackingMenu = true
      }
    }
    notificationObservers.append(menuBeginObserver)

    let menuEndObserver = NotificationCenter.default.addObserver(
      forName: NSMenu.didEndTrackingNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor [weak self] in
        self?.isTrackingMenu = false
      }
    }
    notificationObservers.append(menuEndObserver)

    let activateObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didActivateApplicationNotification,
      object: nil,
      queue: .main
    ) { [weak self] notification in
      let activatedPID = (notification.userInfo?[NSWorkspace.applicationUserInfoKey]
        as? NSRunningApplication)?.processIdentifier
      Task { @MainActor [weak self] in
        self?.handleAppActivation(activatedPID: activatedPID)
      }
    }
    workspaceObservers.append(activateObserver)

    let spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.activeSpaceDidChangeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor [weak self] in
        self?.triggerAutoDismiss()
      }
    }
    workspaceObservers.append(spaceObserver)
  }

  /// Removes all installed monitors/observers and resets `isClosing`.
  public func stop() {
    for monitor in eventMonitors {
      NSEvent.removeMonitor(monitor)
    }
    eventMonitors.removeAll()

    for observer in notificationObservers {
      NotificationCenter.default.removeObserver(observer)
    }
    notificationObservers.removeAll()

    for observer in workspaceObservers {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
    workspaceObservers.removeAll()

    trackedPopoverWindow = nil
    trackedStatusButton = nil
    onDismiss = nil
    isTrackingMenu = false
    isClosing = false
    sessionToken &+= 1
  }

  /// Runs `onDismiss` once per open session. When `auto` is `true`, records the uptime
  /// so a subsequent status-button toggle within the suppression window will not reopen.
  public func requestDismiss(auto: Bool, onDismiss: @escaping @MainActor () -> Void) {
    guard !isClosing else { return }
    isClosing = true
    if auto {
      lastAutoDismissUptime = ProcessInfo.processInfo.systemUptime
    }
    onDismiss()
  }

  /// Returns `true` when clicking the status bar icon should be ignored because
  /// the popover just auto-dismissed.
  public func shouldSuppressToggleOpen() -> Bool {
    PopoverDismissalPolicy.shouldSuppressReopen(
      nowUptime: ProcessInfo.processInfo.systemUptime,
      lastAutoDismissUptime: lastAutoDismissUptime
    )
  }

  private func triggerAutoDismiss() {
    guard let onDismiss else { return }
    requestDismiss(auto: true, onDismiss: onDismiss)
  }

  private func handleGlobalMouseDown() {
    guard onDismiss != nil, !isClosing else { return }
    let mouseLocation = NSEvent.mouseLocation
    if let popoverWindow = trackedPopoverWindow,
       Self.isPoint(mouseLocation, inVisibleChildWindowOf: popoverWindow) {
      return
    }
    let shouldDismiss = PopoverDismissalPolicy.shouldDismissOnOutsideClick(
      mouseLocation: mouseLocation,
      popoverFrame: trackedPopoverWindow?.frame,
      statusButtonFrame: statusButtonScreenFrame()
    )
    if shouldDismiss {
      triggerAutoDismiss()
    }
  }

  private func handleDidResignKey(popoverWindow: NSWindow) {
    guard onDismiss != nil, !isClosing, !isTrackingMenu, trackedPopoverWindow === popoverWindow else {
      return
    }
    let keyWindow = NSApp.keyWindow
    let keyWindowIsPopoverOrChild = Self.isWindow(keyWindow, inHierarchyOf: popoverWindow)
    let hasVisibleChildWindow = Self.hasVisibleChildWindow(of: popoverWindow)
    let shouldDismiss = PopoverDismissalPolicy.shouldDismissOnKeyResign(
      appIsActive: NSApp.isActive,
      keyWindowIsPopoverOrChild: keyWindowIsPopoverOrChild,
      hasVisibleChildWindow: hasVisibleChildWindow,
      mouseDownInStatusButton: isMouseDownInStatusButton()
    )
    if shouldDismiss {
      triggerAutoDismiss()
    }
  }

  private func handleDidResignActive() {
    guard onDismiss != nil, !isClosing else { return }
    guard !isMouseDownInStatusButton() else { return }
    triggerAutoDismiss()
  }

  private func handleAppActivation(activatedPID: Int32?) {
    guard onDismiss != nil, !isClosing, let activatedPID else { return }
    let currentPID = ProcessInfo.processInfo.processIdentifier
    if PopoverDismissalPolicy.shouldDismissOnAppActivation(
      activatedPID: activatedPID,
      currentPID: currentPID
    ) {
      triggerAutoDismiss()
    }
  }

  private func statusButtonScreenFrame() -> CGRect? {
    guard let button = trackedStatusButton, let buttonWindow = button.window else { return nil }
    let rectInWindow = button.convert(button.bounds, to: nil)
    return buttonWindow.convertToScreen(rectInWindow)
  }

  private func isMouseDownInStatusButton() -> Bool {
    guard NSEvent.pressedMouseButtons != 0, let frame = statusButtonScreenFrame() else {
      return false
    }
    return frame.contains(NSEvent.mouseLocation)
  }

  private static func isWindow(_ candidate: NSWindow?, inHierarchyOf root: NSWindow) -> Bool {
    guard let candidate else { return false }
    if candidate === root { return true }

    var parent = candidate.parent
    var visitedParents = Set<ObjectIdentifier>()
    while let current = parent {
      if current === root { return true }
      let id = ObjectIdentifier(current)
      guard visitedParents.insert(id).inserted else { break }
      parent = current.parent
    }

    var stack: [NSWindow] = root.childWindows ?? []
    var visitedChildren = Set<ObjectIdentifier>()
    while let child = stack.popLast() {
      if child === candidate { return true }
      let id = ObjectIdentifier(child)
      guard visitedChildren.insert(id).inserted else { continue }
      if let nested = child.childWindows {
        stack.append(contentsOf: nested)
      }
    }

    return false
  }

  private static func hasVisibleChildWindow(of root: NSWindow) -> Bool {
    var stack: [NSWindow] = root.childWindows ?? []
    var visited = Set<ObjectIdentifier>()
    while let child = stack.popLast() {
      let id = ObjectIdentifier(child)
      guard visited.insert(id).inserted else { continue }
      if child.isVisible {
        return true
      }
      if let nested = child.childWindows {
        stack.append(contentsOf: nested)
      }
    }
    return false
  }

  private static func isPoint(_ point: CGPoint, inVisibleChildWindowOf root: NSWindow) -> Bool {
    var stack: [NSWindow] = root.childWindows ?? []
    var visited = Set<ObjectIdentifier>()
    while let child = stack.popLast() {
      let id = ObjectIdentifier(child)
      guard visited.insert(id).inserted else { continue }
      if child.isVisible && child.frame.contains(point) {
        return true
      }
      if let nested = child.childWindows {
        stack.append(contentsOf: nested)
      }
    }
    return false
  }

  deinit {
    for monitor in eventMonitors {
      NSEvent.removeMonitor(monitor)
    }
    for observer in notificationObservers {
      NotificationCenter.default.removeObserver(observer)
    }
    for observer in workspaceObservers {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
  }
}
