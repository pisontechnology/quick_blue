import XCTest
import CoreBluetooth
import Flutter
import QuickBlueRestorationSummary
@testable import QuickBlueDarwinPluginTypeCheck

private final class Messenger: FlutterBinaryMessenger {}

private final class Registrar: FlutterPluginRegistrar {
    var plugin: QuickBlueDarwinPlugin?
    func messenger() -> FlutterBinaryMessenger { Messenger() }
    func publish(_ value: NSObject) { plugin = value as? QuickBlueDarwinPlugin }
}

final class RestorationTests: XCTestCase {
    private let peripheral = CBPeripheral()
    private let characteristic = CBCharacteristic()
    private var plugin: QuickBlueDarwinPlugin!
    private var manager: CBCentralManager!

    private var deviceId: String { peripheral.identifier.uuidString }

    // The manager is shared, and may still close the links of earlier tests.
    private var linkClosed: Bool {
        manager.testCancelRequests.contains(peripheral.identifier)
    }

    override func setUpWithError() throws {
        QuickBlueDarwinPlugin.restoredLinkClaimTimeout = 0.1
        let service = CBService()
        service.uuid = CBUUID(string: "180d")
        characteristic.uuid = CBUUID(string: "2a37")
        characteristic.properties = [.notify]
        characteristic.service = service
        service.characteristics = [characteristic]
        peripheral.services = [service]
        peripheral.state = .connected

        // Registered, so that the shared delegate hands it the restored state.
        let registrar = Registrar()
        QuickBlueDarwinPlugin.register(with: registrar)
        plugin = try XCTUnwrap(registrar.plugin)
        _ = try plugin.isBluetoothAvailable()
        manager = try XCTUnwrap(CBCentralManager.testInstance)
        manager.state = .poweredOn
        manager.delegate?.centralManager(
            manager,
            willRestoreState: [CBCentralManagerRestoredStatePeripheralsKey: [peripheral]]
        )
    }

    override func tearDown() {
        peripheral.state = .disconnected
        manager.delegate?.centralManager(manager, didDisconnectPeripheral: peripheral, error: nil)
        plugin.detachFromEngine(for: Registrar())
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        QuickBlueDarwinPlugin.restoredLinkClaimTimeout = 30
    }

    func testClosesARestoredLinkNobodyConnectsTo() {
        XCTAssertFalse(linkClosed)
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertTrue(linkClosed)
    }

    func testKeepsARestoredLinkAnEngineConnectsTo() throws {
        try plugin.connectPersistently(deviceId: deviceId)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertFalse(linkClosed)
        XCTAssertFalse(manager.testConnectRequests.contains(peripheral.identifier))
    }

    func testClosesARestoredLinkOnceAnotherEngineIsDoneWithIt() throws {
        let other = QuickBlueDarwinPlugin(
            flutterApi: QuickBlueFlutterApi(binaryMessenger: Messenger()),
            restorationBootstrapPolicy: CoreBluetoothRestorationBootstrapPolicy(persistentOptIn: true)
        )
        defer { other.detachFromEngine(for: Registrar()) }
        try other.connect(deviceId: deviceId)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertFalse(linkClosed)

        try other.disconnect(deviceId: deviceId)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertTrue(linkClosed)
    }

    func testSubscribingToARestoredSubscriptionCompletes() throws {
        try plugin.connect(deviceId: deviceId)
        characteristic.isNotifying = true
        var completed = false
        plugin.setNotifiable(
            deviceId: deviceId,
            service: "180d",
            characteristic: "2a37",
            bleInputProperty: .notification
        ) { result in
            if case .success = result { completed = true }
        }
        XCTAssertTrue(completed)
    }
}

final class RestorationBootstrapTests: XCTestCase {
    func testDoesNotCreateTheManagerBeforeThePermissionPrompt() {
        CBCentralManager.testAuthorization = .notDetermined
        defer { CBCentralManager.testAuthorization = .allowedAlways }
        CBCentralManager.testInstance = nil
        let plugin = QuickBlueDarwinPlugin(
            flutterApi: QuickBlueFlutterApi(binaryMessenger: Messenger()),
            restorationBootstrapPolicy: CoreBluetoothRestorationBootstrapPolicy(persistentOptIn: true)
        )

        plugin.bootstrapStateRestorationIfEnabled()

        XCTAssertNil(CBCentralManager.testInstance)
    }
}
