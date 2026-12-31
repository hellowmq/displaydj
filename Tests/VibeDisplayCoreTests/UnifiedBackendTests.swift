import XCTest
@testable import VibeDisplayCore

final class UnifiedBackendTests: XCTestCase {
    private func display(uuid: String = "B065541D-B57B-4390-A8BC-ABF1531444B8", builtin: Bool = false) -> DisplayInfo {
        DisplayInfo(id: 42, uuid: uuid, slug: "panel", name: "Panel", isBuiltin: builtin,
                    isMain: false, vendorID: 1, modelID: 2, serialNumber: 3, index: 0, width: 1920, height: 1080)
    }

    func testCanonicalIdentityAndNormalizedRead() {
        let backend = DDCBackend(read: { selector in
            XCTAssertEqual(selector, "uuid:b065541d-b57b-4390-a8bc-abf1531444b8")
            return 0.37
        }, write: { _, _ in XCTFail("read must never write"); return false })
        XCTAssertEqual(backend.read(display()), 0.37)
    }

    func testInvalidIdentityAndBuiltinNeverReachHardware() {
        let backend = DDCBackend(read: { _ in XCTFail("invalid target"); return 1 },
                                 write: { _, _ in XCTFail("invalid target"); return true })
        XCTAssertNil(backend.read(display(uuid: "VMS-1-2-3")))
        XCTAssertFalse(backend.write(display(builtin: true), value: 0.4))
        XCTAssertFalse(backend.write(display(), value: .nan))
        XCTAssertFalse(backend.write(display(), value: .infinity))
    }

    func testVerifiedResultAndFailureAreNotGuessed() {
        let backend = DDCBackend(read: { _ in throw VibeError(.backendFailure, "read failed") },
                                 write: { _, value in XCTAssertEqual(value, 0.4); return false })
        XCTAssertNil(backend.read(display()))
        XCTAssertFalse(backend.supports(display()))
        XCTAssertFalse(backend.write(display(), value: 0.4))
    }

    func testBridgeAllowsMainActorDiscovery() throws {
        let value = try SynchronousTask.run { await MainActor.run { 42 } }
        XCTAssertEqual(value, 42)
    }

    func testNonFiniteRelativeTargetsAreRejected() {
        for value in ["+inf", "-inf", "+nan", "-nan", "1e999"] {
            XCTAssertThrowsError(try BrightnessTarget.parse(value), value)
        }
    }

    func testUnpluggedDisplayKeepsRecoveryPoint() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = StateStore(url: directory.appendingPathComponent("state.json"))
        store.mutate { $0.brightnessSnapshots["unplugged-test-display"] = 0.72 }
        let service = BrightnessService(store: store)
        let results = service.restoreAll(ramp: .instant)
        XCTAssertFalse(results.contains { $0.displayUUID == "unplugged-test-display" })
        XCTAssertEqual(store.load().brightnessSnapshots["unplugged-test-display"], 0.72)
        XCTAssertEqual(service.snapshotValues()["unplugged-test-display"], 0.72)
        store.reload()
        XCTAssertEqual(store.load().brightnessSnapshots["unplugged-test-display"], 0.72)
        let manager = AgentSessionManager(brightness: service, store: store)
        _ = manager.panicRestore()
        XCTAssertEqual(store.load().brightnessSnapshots["unplugged-test-display"], 0.72)
    }

    func testGammaOnlyReadAndApplyGiveDimmingHintAndExplicitDimmingWorks() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("displaydj-gamma-hint-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let panel = display()
        let store = StateStore(url: dir.appendingPathComponent("state.json"))
        let registry = DisplayRegistry(loadDisplays: { [panel] })
        var appliedScales: [(UInt32, Float)] = []
        let gamma = GammaBackend(setTransfer: { id, scale in
            appliedScales.append((id, scale))
            return true
        })
        let service = BrightnessService(registry: registry, store: store, backends: [gamma], gamma: gamma)

        XCTAssertThrowsError(try service.read(.all)) { error in
            guard let vibeError = error as? VibeError else {
                return XCTFail("expected VibeError, got \(error)")
            }
            XCTAssertEqual(vibeError.code, .backendFailure)
            XCTAssertTrue(vibeError.hint?.contains("display-cli serve --detach") == true)
            XCTAssertTrue(vibeError.hint?.contains("display-cli dimming set") == true)
        }

        let applyResult = service.apply(.absolute(0.6), to: panel)
        XCTAssertFalse(applyResult.ok)
        XCTAssertEqual(applyResult.transport, .gamma)
        XCTAssertTrue(applyResult.error?.contains("display-cli dimming set") == true)
        XCTAssertTrue(appliedScales.isEmpty)

        XCTAssertEqual(try service.softwareDimming(.all).first?.value, 1.0)
        let dimResults = try service.setSoftwareDimming(0.75, to: .all)
        XCTAssertEqual(dimResults.count, 1)
        XCTAssertTrue(dimResults[0].ok)
        XCTAssertEqual(dimResults[0].applied, 0.75)
        XCTAssertEqual(try service.softwareDimming(.all).first?.value, 0.75)
        XCTAssertEqual(appliedScales.last?.0, panel.id)
        XCTAssertEqual(appliedScales.last?.1, Float(0.75))

        let stopResults = try service.stopSoftwareDimming(.all)
        XCTAssertEqual(stopResults.count, 1)
        XCTAssertTrue(stopResults[0].ok)
        XCTAssertEqual(try service.softwareDimming(.all).first?.value, 1.0)
    }
}
