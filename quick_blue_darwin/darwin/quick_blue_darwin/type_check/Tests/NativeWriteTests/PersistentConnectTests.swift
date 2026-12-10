import XCTest
import CoreBluetooth
import Flutter
import QuickBlueRestorationSummary
@testable import QuickBlueDarwinPluginTypeCheck

private final class Messenger: FlutterBinaryMessenger {}

private final class Registrar: FlutterPluginRegistrar {
    func messenger() -> FlutterBinaryMessenger { Messenger() }
    func publish(_ value: NSObject) {}
}

final class PersistentConnectTests: XCTestCase {
    private let peripheral = CBPeripheral()
    private var plugin: QuickBlueDarwinPlugin!
    private var manager: CBCentralManager!

    private var deviceId: String { peripheral.identifier.uuidString }

    private var connectRequests: Int {
        manager.testConnectRequests.filter { $0 == peripheral.identifier }.count
    }

    override func setUpWithError() throws {
        CBCentralManager.testPeripherals.append(peripheral)
        plugin = QuickBlueDarwinPlugin(
            flutterApi: QuickBlueFlutterApi(binaryMessenger: Messenger()),
            restorationBootstrapPolicy: CoreBluetoothRestorationBootstrapPolicy(persistentOptIn: false)
        )
        _ = try plugin.isBluetoothAvailable()
        manager = try XCTUnwrap(CBCentralManager.testInstance)
        manager.state = .poweredOn
    }

    override func tearDown() {
        plugin.detachFromEngine(for: Registrar())
        runMainQueue()
        CBCentralManager.testPeripherals.removeAll { $0 === peripheral }
    }

    /// Runs reconnects that wait out the minimum interval after a disconnect.
    private func runMainQueue() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    private func connect() {
        peripheral.state = .connected
        manager.delegate?.centralManager(manager, didConnect: peripheral)
    }

    private func drop() {
        peripheral.state = .disconnected
        manager.delegate?.centralManager(manager, didDisconnectPeripheral: peripheral, error: nil)
    }

    func testReconnectsAfterADropUntilDisconnected() throws {
        try plugin.connectPersistently(deviceId: deviceId)
        XCTAssertEqual(connectRequests, 1)
        connect()

        drop()
        XCTAssertEqual(connectRequests, 1)
        runMainQueue()
        XCTAssertEqual(connectRequests, 2)

        try plugin.disconnect(deviceId: deviceId)
        // CoreBluetooth cancels the pending connect without a callback.
        peripheral.state = .disconnected
        runMainQueue()
        XCTAssertEqual(connectRequests, 2)
        XCTAssertThrowsError(try plugin.disconnect(deviceId: deviceId))
    }

    func testFailedAttemptKeepsTheConnection() throws {
        try plugin.connectPersistently(deviceId: deviceId)
        peripheral.state = .disconnected
        manager.delegate?.centralManager(manager, didFailToConnect: peripheral, error: nil)

        XCTAssertNoThrow(try plugin.disconnect(deviceId: deviceId))
    }

    func testConnectsWhenBluetoothTurnsOn() throws {
        manager.state = .poweredOff
        try plugin.connectPersistently(deviceId: deviceId)
        XCTAssertEqual(connectRequests, 0)

        manager.state = .poweredOn
        manager.delegate?.centralManagerDidUpdateState(manager)
        XCTAssertEqual(connectRequests, 1)
        manager.delegate?.centralManagerDidUpdateState(manager)
        XCTAssertEqual(connectRequests, 1)
    }

    func testAlreadyConnectedDeviceIsNotConnectedAgain() throws {
        peripheral.state = .connected
        try plugin.connectPersistently(deviceId: deviceId)
        XCTAssertEqual(connectRequests, 0)
    }

    func testRegularConnectIsNotReissuedAfterADrop() throws {
        try plugin.connect(deviceId: deviceId)
        connect()

        drop()
        runMainQueue()
        XCTAssertEqual(connectRequests, 1)
        XCTAssertThrowsError(try plugin.disconnect(deviceId: deviceId))
    }

    func testRegularConnectFailureEndsTheConnection() throws {
        try plugin.connect(deviceId: deviceId)
        peripheral.state = .disconnected
        manager.delegate?.centralManager(manager, didFailToConnect: peripheral, error: nil)

        XCTAssertThrowsError(try plugin.disconnect(deviceId: deviceId))
    }
}
