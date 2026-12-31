import CoreFoundation
import DisplayDJCore
@testable import DisplayDJUI
import Foundation
import Testing

private struct StaticUpdateChecker: UpdateChecking {
  let result: UpdateCheckResult

  func checkForUpdates(
    product: ProductLine,
    currentVersion: SemanticVersion,
    channel: BuildChannel
  ) async -> UpdateCheckResult {
    result
  }
}

private struct StubUpdateVerifier: UpdatePackageVerifying {
  let package: VerifiedUpdatePackage

  func downloadAndVerify(
    assetURL: URL,
    checksumURL: URL?,
    expectedBundleID: String,
    onProgress: @Sendable @escaping (Double, String) -> Void
  ) async throws -> VerifiedUpdatePackage {
    package
  }
}

private func waitOnMainRunLoop(timeout: TimeInterval, until condition: () -> Bool) {
  let deadline = Date().addingTimeInterval(timeout)
  while !condition() && Date() < deadline {
    CFRunLoopRunInMode(.defaultMode, 0.01, false)
  }
}

@Suite("Update termination scheduling")
@MainActor
struct UpdateTerminationSchedulingTests {

  @Test func scheduledTerminationDefersToMainRunLoopDefaultMode() async {
    var ranSynchronously = true
    var ranOnMainThread = false
    var fired = false

    UpdateManager.scheduleTerminationOnMainRunLoop {
      ranSynchronously = false
      ranOnMainThread = Thread.isMainThread
      fired = true
    }

    #expect(ranSynchronously)
    waitOnMainRunLoop(timeout: 1.0) { fired }
    #expect(!ranSynchronously)
    #expect(ranOnMainThread)
    #expect(fired)
  }

  @Test func applyUpdateDefersTerminationAndCancelOrReapplyPreventsStaleOrDuplicateCalls() async throws {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent("DisplayDJUpdateSched-\(UUID().uuidString)")
    let installDir = root.appendingPathComponent("Applications")
    let tempDir = root.appendingPathComponent("temp")
    let targetApp = installDir.appendingPathComponent("DisplayDJLite.app")
    let extractedApp = tempDir.appendingPathComponent("DisplayDJLite.app")
    try fm.createDirectory(at: targetApp, withIntermediateDirectories: true)
    try fm.createDirectory(at: extractedApp, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: root) }

    let defaultsKey = "DisplayDJLastUpdateCheck_\(ProductLine.lite.rawValue)"
    let previousCheckDate = UserDefaults.standard.object(forKey: defaultsKey)
    defer {
      if let previousCheckDate {
        UserDefaults.standard.set(previousCheckDate, forKey: defaultsKey)
      } else {
        UserDefaults.standard.removeObject(forKey: defaultsKey)
      }
    }

    let release = GitHubReleaseSummary(
      tagName: "lite-v0.3.1",
      name: "Lite 0.3.1",
      body: nil,
      htmlUrl: URL(string: "https://github.com/hellowmq/displaydj/releases/tag/lite-v0.3.1")!,
      publishedAt: Date(),
      isPrerelease: false,
      assets: [
        GitHubAssetSummary(
          name: "displaydj-lite-0.3.1-macos-\(getSystemArchitecture()).zip",
          size: 100,
          downloadURL: URL(string: "https://example.com/update.zip")!
        )
      ]
    )
    let checker = StaticUpdateChecker(
      result: .updateAvailable(
        current: SemanticVersion(major: 0, minor: 3, patch: 0),
        newVersion: SemanticVersion(major: 0, minor: 3, patch: 1),
        release: release,
        isDebugReplacingRelease: false
      )
    )
    let verifier = StubUpdateVerifier(
      package: VerifiedUpdatePackage(
        extractedAppURL: extractedApp,
        temporaryDirectory: tempDir,
        bundleIdentifier: ProductLine.lite.bundleIdentifier,
        version: "0.3.1"
      )
    )

    var terminateCalls = 0
    let manager = UpdateManager(
      product: .lite,
      currentVersion: "0.3.0",
      channel: .release,
      checker: checker,
      verifier: verifier,
      targetBundleURL: targetApp,
      requestTerminate: { terminateCalls += 1 }
    )
    await manager.checkForUpdates(isManual: true)
    await manager.applyUpdate()

    // Must not call terminate synchronously inside applyUpdate's @MainActor Task.
    #expect(manager.isUpdating)
    #expect(terminateCalls == 0)

    // Cancelling before the RunLoop turn must clean up the staged app and skip termination.
    manager.cancelPendingUpdate()
    let remainingStaged = try fm.contentsOfDirectory(atPath: installDir.path)
      .filter { $0.hasPrefix(".DisplayDJ-update-") }
    #expect(remainingStaged.isEmpty)

    // Re-applying in the same RunLoop turn must fire terminate exactly once (stale callback ignored).
    await manager.applyUpdate()
    #expect(manager.isUpdating)
    #expect(terminateCalls == 0)
    waitOnMainRunLoop(timeout: 1.0) { terminateCalls >= 1 }
    waitOnMainRunLoop(timeout: 0.15) { false }
    #expect(terminateCalls == 1)
    manager.cancelPendingUpdate()
  }
}
