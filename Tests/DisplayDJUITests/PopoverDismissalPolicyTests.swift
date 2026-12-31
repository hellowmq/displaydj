import CoreGraphics
import Testing

@testable import DisplayDJUI

@Suite("Popover dismissal policy")
struct PopoverDismissalPolicyTests {
  @Test("Outside click dismisses on primary and secondary display coordinates")
  func outsideClickDismissesAcrossDisplays() {
    let popoverFrame = CGRect(x: -1600, y: 600, width: 360, height: 420)
    let statusButtonFrame = CGRect(x: -1440, y: 1056, width: 32, height: 24)

    #expect(
      PopoverDismissalPolicy.shouldDismissOnOutsideClick(
        mouseLocation: CGPoint(x: -1800, y: 500),
        popoverFrame: popoverFrame,
        statusButtonFrame: statusButtonFrame
      )
    )
    #expect(
      PopoverDismissalPolicy.shouldDismissOnOutsideClick(
        mouseLocation: CGPoint(x: 400, y: 400),
        popoverFrame: popoverFrame,
        statusButtonFrame: statusButtonFrame
      )
    )
    #expect(
      PopoverDismissalPolicy.shouldDismissOnOutsideClick(
        mouseLocation: CGPoint(x: 20, y: 20),
        popoverFrame: nil,
        statusButtonFrame: nil
      )
    )
  }

  @Test("Click inside popover frame or status button frame does not dismiss")
  func insideClickDoesNotDismiss() {
    let popoverFrame = CGRect(x: 100, y: 400, width: 360, height: 400)
    let statusButtonFrame = CGRect(x: 260, y: 804, width: 28, height: 24)

    #expect(
      !PopoverDismissalPolicy.shouldDismissOnOutsideClick(
        mouseLocation: CGPoint(x: 250, y: 600),
        popoverFrame: popoverFrame,
        statusButtonFrame: statusButtonFrame
      )
    )
    #expect(
      !PopoverDismissalPolicy.shouldDismissOnOutsideClick(
        mouseLocation: CGPoint(x: 274, y: 816),
        popoverFrame: popoverFrame,
        statusButtonFrame: statusButtonFrame
      )
    )
  }

  @Test("Key resign dismisses when app is inactive")
  func keyResignDismissesWhenAppInactive() {
    #expect(
      PopoverDismissalPolicy.shouldDismissOnKeyResign(
        appIsActive: false,
        keyWindowIsPopoverOrChild: false,
        hasVisibleChildWindow: false,
        mouseDownInStatusButton: false
      )
    )
    #expect(
      PopoverDismissalPolicy.shouldDismissOnKeyResign(
        appIsActive: false,
        keyWindowIsPopoverOrChild: true,
        hasVisibleChildWindow: true,
        mouseDownInStatusButton: false
      )
    )
  }

  @Test("Key resign dismisses when system popup steals key focus while app stays active")
  func keyResignDismissesForSystemMenuBarPopup() {
    #expect(
      PopoverDismissalPolicy.shouldDismissOnKeyResign(
        appIsActive: true,
        keyWindowIsPopoverOrChild: false,
        hasVisibleChildWindow: false,
        mouseDownInStatusButton: false
      )
    )
  }

  @Test("Key resign preserves nested child popover such as Lite help popover")
  func keyResignPreservesChildPopover() {
    #expect(
      !PopoverDismissalPolicy.shouldDismissOnKeyResign(
        appIsActive: true,
        keyWindowIsPopoverOrChild: true,
        hasVisibleChildWindow: false,
        mouseDownInStatusButton: false
      )
    )
    #expect(
      !PopoverDismissalPolicy.shouldDismissOnKeyResign(
        appIsActive: true,
        keyWindowIsPopoverOrChild: false,
        hasVisibleChildWindow: true,
        mouseDownInStatusButton: false
      )
    )
    #expect(
      !PopoverDismissalPolicy.shouldDismissOnKeyResign(
        appIsActive: true,
        keyWindowIsPopoverOrChild: true,
        hasVisibleChildWindow: true,
        mouseDownInStatusButton: false
      )
    )
  }

  @Test("Key resign defers to togglePopover when mouse is down in status button")
  func keyResignIgnoresStatusButtonMouseDown() {
    #expect(
      !PopoverDismissalPolicy.shouldDismissOnKeyResign(
        appIsActive: false,
        keyWindowIsPopoverOrChild: false,
        hasVisibleChildWindow: false,
        mouseDownInStatusButton: true
      )
    )
    #expect(
      !PopoverDismissalPolicy.shouldDismissOnKeyResign(
        appIsActive: true,
        keyWindowIsPopoverOrChild: false,
        hasVisibleChildWindow: false,
        mouseDownInStatusButton: true
      )
    )
  }

  @Test("App activation dismisses only when another PID becomes active")
  func appActivationPolicy() {
    #expect(
      PopoverDismissalPolicy.shouldDismissOnAppActivation(
        activatedPID: 2002,
        currentPID: 1001
      )
    )
    #expect(
      !PopoverDismissalPolicy.shouldDismissOnAppActivation(
        activatedPID: 1001,
        currentPID: 1001
      )
    )
  }

  @Test("Reopen suppression blocks only within the bounce window")
  func reopenSuppressionWindow() {
    #expect(
      !PopoverDismissalPolicy.shouldSuppressReopen(
        nowUptime: 100.0,
        lastAutoDismissUptime: nil
      )
    )
    #expect(
      PopoverDismissalPolicy.shouldSuppressReopen(
        nowUptime: 100.0,
        lastAutoDismissUptime: 100.0
      )
    )
    #expect(
      PopoverDismissalPolicy.shouldSuppressReopen(
        nowUptime: 100.24,
        lastAutoDismissUptime: 100.0
      )
    )
    #expect(
      !PopoverDismissalPolicy.shouldSuppressReopen(
        nowUptime: 100.25,
        lastAutoDismissUptime: 100.0
      )
    )
    #expect(
      !PopoverDismissalPolicy.shouldSuppressReopen(
        nowUptime: 101.0,
        lastAutoDismissUptime: 100.0
      )
    )
    #expect(
      !PopoverDismissalPolicy.shouldSuppressReopen(
        nowUptime: 99.9,
        lastAutoDismissUptime: 100.0
      )
    )
  }
}

@MainActor
@Suite("Popover dismissal coordinator")
struct PopoverDismissalCoordinatorTests {
  @Test("requestDismiss is idempotent within a single open session")
  func requestDismissIsIdempotent() {
    let coordinator = PopoverDismissalCoordinator()
    var count = 0

    coordinator.requestDismiss(auto: false) { count += 1 }
    coordinator.requestDismiss(auto: true) { count += 1 }

    #expect(count == 1)
    #expect(coordinator.isClosing)
    #expect(coordinator.lastAutoDismissUptime == nil)
    #expect(!coordinator.shouldSuppressToggleOpen())
  }

  @Test("auto dismiss records uptime and suppresses immediate toggle reopen")
  func autoDismissSuppressesReopen() {
    let coordinator = PopoverDismissalCoordinator()
    var count = 0

    coordinator.requestDismiss(auto: true) { count += 1 }

    #expect(count == 1)
    #expect(coordinator.isClosing)
    #expect(coordinator.lastAutoDismissUptime != nil)
    #expect(coordinator.shouldSuppressToggleOpen())
  }

  @Test("stop resets isClosing and advances sessionToken to invalidate stale completions")
  func stopResetsClosingAndAdvancesSessionToken() {
    let coordinator = PopoverDismissalCoordinator()
    let initialToken = coordinator.sessionToken
    #expect(coordinator.matches(initialToken))

    coordinator.requestDismiss(auto: false) {}
    #expect(coordinator.isClosing)

    coordinator.stop()
    #expect(!coordinator.isClosing)
    #expect(!coordinator.matches(initialToken))
    #expect(coordinator.sessionToken != initialToken)
    #expect(coordinator.matches(coordinator.sessionToken))
  }
}
