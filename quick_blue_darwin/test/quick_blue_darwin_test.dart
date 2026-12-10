import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_blue_darwin/quick_blue_darwin.dart';
import 'package:quick_blue_darwin/src/messages.g.dart' as messages;
import 'package:quick_blue_platform_interface/quick_blue_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const configureChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.configure';
  const isAppleAccessorySetupSupportedChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.'
      'isAppleAccessorySetupSupported';
  const showAppleAccessoryPickerChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.'
      'showAppleAccessoryPicker';
  const getAppleAccessoriesChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.getAppleAccessories';
  const removeAppleAccessoryChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.removeAppleAccessory';
  const isBluetoothAvailableChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.isBluetoothAvailable';
  const startScanChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.startScan';
  const stopScanChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.stopScan';
  const getConnectedPeripheralsChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.getConnectedPeripherals';
  const connectChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.connect';
  const connectPersistentlyChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.connectPersistently';
  const disconnectChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.disconnect';
  const discoverServicesChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.discoverServices';
  const setNotifiableChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.setNotifiable';
  const readValueChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.readValue';
  const requestMtuChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.requestMtu';
  const writeValueChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.writeValue';
  const bluetoothStateChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueEventApi.bluetoothState';
  const scanResultChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueEventApi.scanResults';
  const l2capSocketEventsChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueEventApi.l2CapSocketEvents';
  const restorationEventsChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueEventApi.'
      'restorationEvents';
  const openL2capChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.openL2cap';
  const writeL2capChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.writeL2cap';
  const closeL2capChannelName =
      'dev.flutter.pigeon.quick_blue_darwin.QuickBlueApi.closeL2cap';

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            closeL2capChannelName,
            messages.QuickBlueApi.pigeonChannelCodec,
          ),
          (_) async => <Object?>[null],
        );
  });

  tearDown(() {
    for (final name in const [
      configureChannelName,
      isAppleAccessorySetupSupportedChannelName,
      showAppleAccessoryPickerChannelName,
      getAppleAccessoriesChannelName,
      removeAppleAccessoryChannelName,
      isBluetoothAvailableChannelName,
      startScanChannelName,
      stopScanChannelName,
      getConnectedPeripheralsChannelName,
      connectChannelName,
      connectPersistentlyChannelName,
      disconnectChannelName,
      discoverServicesChannelName,
      setNotifiableChannelName,
      readValueChannelName,
      requestMtuChannelName,
      writeValueChannelName,
      openL2capChannelName,
      writeL2capChannelName,
      closeL2capChannelName,
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            BasicMessageChannel<Object?>(
              name,
              messages.QuickBlueApi.pigeonChannelCodec,
            ),
            null,
          );
    }
    for (final name in const [
      bluetoothStateChannelName,
      scanResultChannelName,
      l2capSocketEventsChannelName,
      restorationEventsChannelName,
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(name, null);
    }
    messages.QuickBlueFlutterApi.setUp(null);
    QuickBlueInstrumentation.observer = _RestorationRecordingObserver();
    QuickBlueInstrumentation.observer = null;
  });

  test('registers as platform implementation', () {
    final previous = QuickBluePlatform.instance;
    try {
      QuickBlueDarwin.registerWith();
      expect(QuickBluePlatform.instance, isA<QuickBlueDarwin>());
    } finally {
      QuickBluePlatform.instance = previous;
    }
  });

  test('configure forwards maintainState to the host API', () async {
    Object? sentMessage;
    const channel = BasicMessageChannel<Object?>(
      configureChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(channel, (message) async {
          sentMessage = message;
          return <Object?>[null];
        });

    await QuickBlueDarwin().configure(maintainState: true);

    final message = sentMessage as List<Object?>;
    final configuration =
        message.single as messages.PlatformDarwinConfiguration;
    expect(configuration.maintainState, isTrue);
  });

  test('maps Apple AccessorySetupKit host API calls', () async {
    final sentMessages = <String, Object?>{};
    for (final name in const <String>[
      isAppleAccessorySetupSupportedChannelName,
      showAppleAccessoryPickerChannelName,
      getAppleAccessoriesChannelName,
      removeAppleAccessoryChannelName,
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            BasicMessageChannel<Object?>(
              name,
              messages.QuickBlueApi.pigeonChannelCodec,
            ),
            (message) async {
              sentMessages[name] = message;
              return switch (name) {
                isAppleAccessorySetupSupportedChannelName => <Object?>[true],
                showAppleAccessoryPickerChannelName => <Object?>[
                  messages.PlatformAppleAccessory(
                    deviceId: 'device-a',
                    displayName: 'Sensor',
                  ),
                ],
                getAppleAccessoriesChannelName => <Object?>[
                  <messages.PlatformAppleAccessory>[
                    messages.PlatformAppleAccessory(
                      deviceId: 'device-a',
                      displayName: 'Sensor',
                    ),
                  ],
                ],
                _ => <Object?>[null],
              };
            },
          );
    }

    final platform = QuickBlueDarwin();
    final item = AppleAccessoryPickerItem(
      displayName: 'Sensor',
      productImage: Uint8List.fromList(<int>[1, 2, 3]),
      discovery: AppleAccessoryDiscovery(
        serviceUuid: '180d',
        nameSubstring: 'Sensor',
        serviceData: Uint8List.fromList(<int>[1]),
        serviceDataMask: Uint8List.fromList(<int>[255]),
        immediate: true,
      ),
      migrationDeviceId: '00000000-0000-0000-0000-000000000001',
    );

    expect(await platform.isAppleAccessorySetupSupported(), isTrue);
    expect(
      await platform.capabilities(),
      const QuickBlueCapabilities(
        bonding: BluetoothBondingCapability.unsupported,
        mtu: BluetoothMtuCapability.readNegotiated,
        gattServiceChanges:
            BluetoothGattServiceChangeCapability.invalidatedServices,
        connectedDeviceLookup:
            BluetoothConnectedDeviceLookupCapability.requiresServiceUuids,
        supportsL2capSockets: true,
        supportsCompanionAssociation: false,
        supportsAppleAccessorySetup: true,
      ),
    );
    expect(
      await platform.showAppleAccessoryPicker(<AppleAccessoryPickerItem>[item]),
      const AppleAccessory(deviceId: 'device-a', displayName: 'Sensor'),
    );
    expect(await platform.getAppleAccessories(), <AppleAccessory>[
      const AppleAccessory(deviceId: 'device-a', displayName: 'Sensor'),
    ]);
    await platform.removeAppleAccessory('device-a');

    final pickerMessage =
        sentMessages[showAppleAccessoryPickerChannelName] as List<Object?>;
    final pickerItem =
        (pickerMessage.single as List<Object?>).single
            as messages.PlatformAppleAccessoryPickerItem;
    expect(pickerItem.displayName, 'Sensor');
    expect(pickerItem.productImage, Uint8List.fromList(<int>[1, 2, 3]));
    expect(pickerItem.discovery.serviceUuid, '180d');
    expect(pickerItem.discovery.nameSubstring, 'Sensor');
    expect(pickerItem.discovery.serviceData, Uint8List.fromList(<int>[1]));
    expect(
      pickerItem.discovery.serviceDataMask,
      Uint8List.fromList(<int>[255]),
    );
    expect(pickerItem.discovery.immediate, isTrue);
    expect(
      pickerItem.migrationDeviceId,
      '00000000-0000-0000-0000-000000000001',
    );
    expect(sentMessages[removeAppleAccessoryChannelName], <Object?>[
      'device-a',
    ]);
  });

  test('forwards core host API calls', () async {
    final sentMessages = <String, Object?>{};
    for (final name in const [
      isBluetoothAvailableChannelName,
      getConnectedPeripheralsChannelName,
      stopScanChannelName,
      connectChannelName,
      disconnectChannelName,
      discoverServicesChannelName,
      setNotifiableChannelName,
      readValueChannelName,
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            BasicMessageChannel<Object?>(
              name,
              messages.QuickBlueApi.pigeonChannelCodec,
            ),
            (message) async {
              sentMessages[name] = message;
              if (name == isBluetoothAvailableChannelName) {
                return <Object?>[true];
              }
              if (name == getConnectedPeripheralsChannelName) {
                return <Object?>[
                  <messages.Peripheral>[
                    messages.Peripheral(id: 'device-a', name: 'Device A'),
                  ],
                ];
              }
              if (name == readValueChannelName) {
                return <Object?>[
                  Uint8List.fromList(<int>[1, 2]),
                ];
              }
              return <Object?>[null];
            },
          );
    }

    final platform = QuickBlueDarwin();

    expect(await platform.isBluetoothAvailable(), isTrue);
    final connectedDevices = await platform.connectedDevices(
      serviceUuids: const <String>['180d'],
    );
    await platform.stopScan();
    await platform.connect('device-a');
    await platform.disconnect('device-a');
    await platform.discoverServices('device-a');
    await platform.setNotifiable(
      'device-a',
      'service-a',
      'characteristic-a',
      BleInputProperty.indication,
    );
    await platform.readValue('device-a', 'service-a', 'characteristic-a');

    expect(sentMessages[isBluetoothAvailableChannelName], isNull);
    expect(sentMessages[getConnectedPeripheralsChannelName], <Object?>[
      <String>['180d'],
    ]);
    expect(connectedDevices.map((device) => device.id), <String>['device-a']);
    expect(sentMessages[stopScanChannelName], isNull);
    expect(sentMessages[connectChannelName], <Object?>['device-a']);
    expect(sentMessages[disconnectChannelName], <Object?>['device-a']);
    expect(sentMessages[discoverServicesChannelName], <Object?>['device-a']);
    expect(sentMessages[setNotifiableChannelName], <Object?>[
      'device-a',
      'service-a',
      'characteristic-a',
      messages.PlatformBleInputProperty.indication,
    ]);
    expect(sentMessages[readValueChannelName], <Object?>[
      'device-a',
      'service-a',
      'characteristic-a',
    ]);
  });

  test('companion APIs throw QuickBlueException', () async {
    final platform = QuickBlueDarwin();

    expect(await platform.isCompanionAssociationSupported(), isFalse);
    expect(
      platform.companionAssociate(CompanionAssociationRequest.ble()),
      throwsA(
        isA<QuickBlueException>().having(
          (error) => error.code,
          'code',
          QuickBlueErrorCode.unsupported,
        ),
      ),
    );
    expect(
      () => platform.companionDisassociate(42),
      throwsA(
        isA<QuickBlueException>().having(
          (error) => error.code,
          'code',
          QuickBlueErrorCode.unsupported,
        ),
      ),
    );
    expect(
      platform.getCompanionAssociations(),
      throwsA(
        isA<QuickBlueException>().having(
          (error) => error.code,
          'code',
          QuickBlueErrorCode.unsupported,
        ),
      ),
    );
  });

  test('pairing APIs throw QuickBlueException', () async {
    final platform = QuickBlueDarwin();

    expect(
      platform.bondState('device-a'),
      throwsA(
        isA<QuickBlueException>()
            .having(
              (error) => error.code,
              'code',
              QuickBlueErrorCode.unsupported,
            )
            .having((error) => error.operation, 'operation', 'bondState'),
      ),
    );
    expect(
      () => platform.pair('device-a'),
      throwsA(
        isA<QuickBlueException>()
            .having(
              (error) => error.code,
              'code',
              QuickBlueErrorCode.unsupported,
            )
            .having((error) => error.operation, 'operation', 'pair'),
      ),
    );
  });

  test('maps bluetooth state events', () async {
    _mockEventChannel(bluetoothStateChannelName, <Object?>[
      messages.PlatformBluetoothState.unknown,
      messages.PlatformBluetoothState.unavailable,
      messages.PlatformBluetoothState.unauthorized,
      messages.PlatformBluetoothState.poweredOff,
      messages.PlatformBluetoothState.poweredOn,
    ]);

    await expectLater(
      QuickBlueDarwin().bluetoothStateStream.take(5),
      emitsInOrder(const <BlueBluetoothState>[
        BlueBluetoothState.unknown,
        BlueBluetoothState.unavailable,
        BlueBluetoothState.unauthorized,
        BlueBluetoothState.poweredOff,
        BlueBluetoothState.poweredOn,
      ]),
    );
  });

  test('maps aggregate restoration callbacks to the typed observer', () async {
    _mockEventChannel(restorationEventsChannelName, <Object?>[
      messages.PlatformDarwinRestorationEvent(
        restoredPeripheralCount: 5,
        disconnectedPeripheralCount: 1,
        connectingPeripheralCount: 1,
        connectedPeripheralCount: 2,
        disconnectingPeripheralCount: 0,
        unknownPeripheralCount: 1,
        scanningRestored: true,
        restoredScanServiceCount: 3,
      ),
    ]);
    final observer = _RestorationRecordingObserver();
    QuickBlueInstrumentation.observer = observer;

    final platform = QuickBlueDarwin();
    platform.startObservingDarwinRestoration();
    await pumpEventQueue();

    final event = observer.events.single;
    expect(event.restoredPeripheralCount, 5);
    expect(event.disconnectedPeripheralCount, 1);
    expect(event.connectingPeripheralCount, 1);
    expect(event.connectedPeripheralCount, 2);
    expect(event.disconnectingPeripheralCount, 0);
    expect(event.unknownPeripheralCount, 1);
    expect(event.scanningRestored, isTrue);
    expect(event.restoredScanServiceCount, 3);

    platform.startObservingDarwinRestoration();
    await pumpEventQueue();
    expect(observer.events, hasLength(1));
  });

  test('maps scan result events', () async {
    _mockEventChannel(scanResultChannelName, <Object?>[
      messages.PlatformScanResult(
        name: 'device-a',
        deviceId: 'device-a',
        manufacturerDataHead: Uint8List.fromList(<int>[1, 2]),
        manufacturerData: Uint8List.fromList(<int>[3, 4]),
        rssi: -40,
        serviceUuids: const <String>['180d'],
        serviceData: {
          '180d': Uint8List.fromList(<int>[7, 8]),
        },
      ),
    ]);

    await expectLater(
      QuickBlueDarwin().scanResultStream.take(1),
      emits(
        isA<BlueScanResult>()
            .having((result) => result.name, 'name', 'device-a')
            .having((result) => result.deviceId, 'deviceId', 'device-a')
            .having((result) => result.rssi, 'rssi', -40)
            .having(
              (result) => result.serviceData['180d'],
              'serviceData',
              Uint8List.fromList(<int>[7, 8]),
            )
            .having((result) => result.serviceUuids, 'serviceUuids', ['180d']),
      ),
    );
  });

  test('raw scan results apply the active service-data filter', () async {
    _mockEventChannel(scanResultChannelName, <Object?>[
      messages.PlatformScanResult(
        name: 'non-match',
        deviceId: 'device-a',
        manufacturerDataHead: Uint8List(0),
        manufacturerData: Uint8List(0),
        rssi: -40,
        serviceUuids: const <String>[],
        serviceData: <String, Uint8List>{
          '180f': Uint8List.fromList(<int>[1, 2]),
        },
      ),
      messages.PlatformScanResult(
        name: 'match',
        deviceId: 'device-b',
        manufacturerDataHead: Uint8List(0),
        manufacturerData: Uint8List(0),
        rssi: -40,
        serviceUuids: const <String>[],
        serviceData: <String, Uint8List>{
          '0000180a-0000-1000-8000-00805f9b34fb': Uint8List.fromList(<int>[
            1,
            2,
            3,
          ]),
        },
      ),
    ]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            startScanChannelName,
            messages.QuickBlueApi.pigeonChannelCodec,
          ),
          (_) async => <Object?>[],
        );

    final platform = QuickBlueDarwin();
    await platform.startScan(
      scanFilter: ScanFilter(
        serviceData: <String, Uint8List>{
          '180a': Uint8List.fromList(<int>[1, 2]),
        },
      ),
    );

    await expectLater(
      platform.scanResultStream.take(1),
      emits(
        isA<BlueScanResult>().having(
          (result) => result.deviceId,
          'deviceId',
          'device-b',
        ),
      ),
    );
  });

  test('reuses the scan result event stream', () {
    final platform = QuickBlueDarwin();

    expect(platform.scanResultStream, same(platform.scanResultStream));
  });

  test('startScan sends null filters for an unfiltered scan', () async {
    Object? sentMessage;
    const channel = BasicMessageChannel<Object?>(
      startScanChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(channel, (message) async {
          sentMessage = message;
          return <Object?>[];
        });

    await QuickBlueDarwin().startScan();

    final message = sentMessage as List<Object?>;
    expect(message[0], isNull);
    expect(message[1], isNull);
    expect(message[2], isNull);
    final options = message[3] as messages.PlatformDarwinScanOptions;
    expect(options.allowDuplicates, isTrue);
    expect(options.solicitedServiceUuids, isEmpty);
  });

  test(
    'startScan forwards non-empty service UUID and manufacturer filters',
    () async {
      Object? sentMessage;
      const channel = BasicMessageChannel<Object?>(
        startScanChannelName,
        messages.QuickBlueApi.pigeonChannelCodec,
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(channel, (message) async {
            sentMessage = message;
            return <Object?>[];
          });

      final manufacturerData = <int, Uint8List>{
        76: Uint8List.fromList(<int>[1, 2, 3]),
      };

      await QuickBlueDarwin().startScan(
        scanFilter: ScanFilter(
          serviceUuids: const <String>['180d'],
          manufacturerData: manufacturerData,
        ),
      );

      final message = sentMessage as List<Object?>;
      expect(message[0], <String>['180d']);
      expect(message[1], manufacturerData);
      expect(message[2], isNull);
      final options = message[3] as messages.PlatformDarwinScanOptions;
      expect(options.allowDuplicates, isTrue);
      expect(options.solicitedServiceUuids, isEmpty);
    },
  );

  test('startScan forwards Darwin scan options', () async {
    Object? sentMessage;
    const channel = BasicMessageChannel<Object?>(
      startScanChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(channel, (message) async {
          sentMessage = message;
          return <Object?>[];
        });

    await QuickBlueDarwin().startScan(
      scanOptions: ScanOptions(
        allowDuplicates: false,
        darwin: DarwinScanOptions(
          solicitedServiceUuids: const <String>['180f'],
        ),
      ),
    );

    final message = sentMessage as List<Object?>;
    expect(message[2], isNull);
    final options = message[3] as messages.PlatformDarwinScanOptions;
    expect(options.allowDuplicates, isFalse);
    expect(options.solicitedServiceUuids, <String>['180f']);
  });

  test(
    'requestMtu forwards the device and returns the negotiated MTU',
    () async {
      Object? sentMessage;
      const channel = BasicMessageChannel<Object?>(
        requestMtuChannelName,
        messages.QuickBlueApi.pigeonChannelCodec,
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(channel, (message) async {
            sentMessage = message;
            return <Object?>[247];
          });

      final mtu = await QuickBlueDarwin().requestMtu('device-a', 512);

      expect(sentMessage, <Object?>['device-a', 512]);
      expect(mtu, 247);
    },
  );

  test(
    'forwards known connection states and ignores unknown connection states',
    () async {
      const channel = BasicMessageChannel<Object?>(
        isBluetoothAvailableChannelName,
        messages.QuickBlueApi.pigeonChannelCodec,
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            channel,
            (_) async => <Object?>[true],
          );

      final platform = QuickBlueDarwin();
      await platform.isBluetoothAvailable();
      final connectionEvents = <BluetoothConnectionStateChange>[];
      final subscription = platform.connectionStateStream.listen(
        connectionEvents.add,
      );

      await _sendFlutterApiMessage(
        'onConnectionStateChange',
        messages.PlatformConnectionStateChange(
          deviceId: 'device-a',
          state: messages.PlatformConnectionState.connected,
          gattStatus: messages.PlatformGattStatus.success,
        ),
      );
      await _sendFlutterApiMessage(
        'onConnectionStateChange',
        messages.PlatformConnectionStateChange(
          deviceId: 'device-a',
          state: messages.PlatformConnectionState.unknown,
          gattStatus: messages.PlatformGattStatus.failure,
        ),
      );
      await _sendFlutterApiMessage(
        'onConnectionStateChange',
        messages.PlatformConnectionStateChange(
          deviceId: 'device-a',
          state: messages.PlatformConnectionState.disconnected,
          gattStatus: messages.PlatformGattStatus.failure,
          errorDomain: 'CBErrorDomain',
          errorCode: 14,
          errorMessage: 'Peer removed pairing information',
        ),
      );

      await pumpEventQueue();

      expect(connectionEvents, hasLength(2));
      expect(
        connectionEvents.first,
        BluetoothConnectionStateChange(
          deviceId: 'device-a',
          state: BlueConnectionState.connected,
          status: BleStatus.success,
        ),
      );
      expect(connectionEvents.last.deviceId, 'device-a');
      expect(connectionEvents.last.state, BlueConnectionState.disconnected);
      expect(connectionEvents.last.status, BleStatus.failure);
      expect(
        connectionEvents.last.error,
        isA<QuickBlueSecurityException>()
            .having(
              (error) => error.reason,
              'reason',
              QuickBlueSecurityErrorReason.peerRemovedPairingInformation,
            )
            .having(
              (error) => error.nativeDomain,
              'nativeDomain',
              'CBErrorDomain',
            )
            .having((error) => error.nativeCode, 'nativeCode', 14),
      );

      await subscription.cancel();
    },
  );

  test('maps L2CAP socket events and forwards socket writes', () async {
    _mockEventChannel(l2capSocketEventsChannelName, <Object?>[
      messages.PlatformL2CapSocketEvent(deviceId: 'device-a', opened: true),
    ]);

    final sentMessages = <String, Object?>{};
    const writeL2capMessage = BasicMessageChannel<Object?>(
      writeL2capChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(writeL2capMessage, (
          message,
        ) async {
          sentMessages[writeL2capChannelName] = message;
          return <Object?>[null];
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            openL2capChannelName,
            messages.QuickBlueApi.pigeonChannelCodec,
          ),
          (_) async => <Object?>[null],
        );

    final platform = QuickBlueDarwin();
    final socket = await platform.openL2cap('device-a', 25);

    for (final event in [
      messages.PlatformL2CapSocketEvent(
        deviceId: 'device-a',
        data: Uint8List.fromList([1, 2]),
      ),
      messages.PlatformL2CapSocketEvent(
        deviceId: 'other-device',
        error: 'ignored',
      ),
      messages.PlatformL2CapSocketEvent(
        deviceId: 'device-a',
        error: 'read-failed',
      ),
    ]) {
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            l2capSocketEventsChannelName,
            messages.pigeonMethodCodec.encodeSuccessEnvelope(event),
            (_) {},
          );
    }
    await expectLater(
      socket.stream.take(3),
      emitsInAnyOrder(<Matcher>[
        isA<BleL2CapSocketEventData>()
            .having((event) => event.deviceId, 'deviceId', 'device-a')
            .having(
              (event) => event.data,
              'data',
              Uint8List.fromList(<int>[1, 2]),
            ),
        isA<BleL2CapSocketEventError>()
            .having((event) => event.deviceId, 'deviceId', 'device-a')
            .having((event) => event.error, 'error', 'read-failed'),
        isA<BleL2CapSocketEventOpened>().having(
          (event) => event.deviceId,
          'deviceId',
          'device-a',
        ),
      ]),
    );

    socket.sink.add(Uint8List.fromList(<int>[3, 4]));
    socket.sink.addError(Exception('ignored'));
    socket.sink.close();
    await pumpEventQueue();

    expect(sentMessages[writeL2capChannelName], <Object?>[
      'device-a',
      Uint8List.fromList(<int>[3, 4]),
    ]);
  });

  test('connect surfaces peer-removed pairing information', () async {
    const channel = BasicMessageChannel<Object?>(
      connectChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          channel,
          (_) async => <Object?>[null],
        );

    final platform = QuickBlueDarwin();
    final connect = platform.device('device-a').connect();
    final connectExpectation = expectLater(
      connect,
      throwsA(
        isA<QuickBlueSecurityException>()
            .having(
              (error) => error.reason,
              'reason',
              QuickBlueSecurityErrorReason.peerRemovedPairingInformation,
            )
            .having((error) => error.operation, 'operation', 'connection')
            .having((error) => error.deviceId, 'deviceId', 'device-a')
            .having(
              (error) => error.recoveryResult,
              'recoveryResult',
              QuickBlueSecurityRecoveryResult.userActionRequired,
            ),
      ),
    );
    await pumpEventQueue();
    await _sendFlutterApiMessage(
      'onConnectionStateChange',
      messages.PlatformConnectionStateChange(
        deviceId: 'device-a',
        state: messages.PlatformConnectionState.disconnected,
        gattStatus: messages.PlatformGattStatus.failure,
        errorDomain: 'CBErrorDomain',
        errorCode: 14,
        errorMessage: 'Peer removed pairing information',
      ),
    );

    await connectExpectation;
  });

  test('connectPersistently leaves drops and reconnects to state events until '
      'disconnect', () async {
    final sentMessages = <String, Object?>{};
    for (final name in const [
      connectPersistentlyChannelName,
      disconnectChannelName,
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            BasicMessageChannel<Object?>(
              name,
              messages.QuickBlueApi.pigeonChannelCodec,
            ),
            (message) async {
              sentMessages[name] = message;
              return <Object?>[null];
            },
          );
    }
    final platform = QuickBlueDarwin();
    final device = platform.device('device-a');
    final events = <BluetoothConnectionStateChange>[];
    final subscription = device.connectionStateStream.listen(events.add);
    addTearDown(subscription.cancel);

    await platform.connectPersistently('device-a');
    expect(sentMessages[connectPersistentlyChannelName], <Object?>['device-a']);

    Future<void> sendState(
      messages.PlatformConnectionState state, {
      messages.PlatformGattStatus status = messages.PlatformGattStatus.success,
    }) {
      return _sendFlutterApiMessage(
        'onConnectionStateChange',
        messages.PlatformConnectionStateChange(
          deviceId: 'device-a',
          state: state,
          gattStatus: status,
          errorDomain: status == messages.PlatformGattStatus.failure
              ? 'CBErrorDomain'
              : null,
          errorCode: status == messages.PlatformGattStatus.failure ? 6 : null,
        ),
      );
    }

    await sendState(messages.PlatformConnectionState.connected);
    await sendState(
      messages.PlatformConnectionState.disconnected,
      status: messages.PlatformGattStatus.failure,
    );
    await sendState(messages.PlatformConnectionState.connected);

    var disconnected = false;
    final disconnect = device.disconnect().then((_) => disconnected = true);
    await pumpEventQueue();
    expect(sentMessages[disconnectChannelName], <Object?>['device-a']);
    expect(disconnected, isFalse);
    await sendState(messages.PlatformConnectionState.disconnected);
    await disconnect;

    expect(events.map((event) => event.state), <BlueConnectionState>[
      BlueConnectionState.connected,
      BlueConnectionState.disconnected,
      BlueConnectionState.connected,
      BlueConnectionState.disconnected,
    ]);
    expect(
      events[1].error?.failureReason,
      QuickBlueFailureReason.remoteDisconnected,
    );
    expect(events[3].error, isNull);
  });

  test('emits stream error for malformed L2CAP events', () async {
    _mockEventChannel(l2capSocketEventsChannelName, <Object?>[
      messages.PlatformL2CapSocketEvent(deviceId: 'device-a', opened: true),
      messages.PlatformL2CapSocketEvent(deviceId: 'device-a'),
    ]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            openL2capChannelName,
            messages.QuickBlueApi.pigeonChannelCodec,
          ),
          (_) async => <Object?>[null],
        );

    final platform = QuickBlueDarwin();
    final socket = await platform.openL2cap('device-a', 25);

    await expectLater(
      socket.stream.skip(1),
      emitsError(
        isA<QuickBlueException>()
            .having(
              (error) => error.code,
              'code',
              QuickBlueErrorCode.invalidState,
            )
            .having(
              (error) => error.message,
              'message',
              'Unknown L2CAP event.',
            ),
      ),
    );
  });

  test('writeValue completes when the host replies with success', () async {
    Object? sentMessage;
    const channel = BasicMessageChannel<Object?>(
      writeValueChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(channel, (message) async {
          sentMessage = message;
          return <Object?>[null];
        });

    final value = Uint8List.fromList(<int>[0xab, 0xcd]);
    await QuickBlueDarwin().writeValue(
      'device-a',
      '180d',
      '2a37',
      value,
      BleOutputProperty.withResponse,
    );

    expect(sentMessage, <Object?>[
      'device-a',
      '180d',
      '2a37',
      value,
      messages.PlatformBleOutputProperty.withResponse,
    ]);
  });

  test('writeValue maps a native failure with operation context', () async {
    const channel = BasicMessageChannel<Object?>(
      writeValueChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(channel, (message) async {
          return <Object?>[
            'WriteFailed',
            'boom',
            <String, Object>{'domain': 'CBATTErrorDomain', 'code': 2},
          ];
        });

    await expectLater(
      QuickBlueDarwin().writeValue(
        'device-a',
        '180d',
        '2a37',
        Uint8List.fromList(<int>[0x01]),
        BleOutputProperty.withResponse,
      ),
      throwsA(
        isA<QuickBlueException>()
            .having(
              (error) => error.code,
              'code',
              QuickBlueErrorCode.operationFailed,
            )
            .having((error) => error.operation, 'operation', 'writeValue')
            .having((error) => error.deviceId, 'deviceId', 'device-a')
            .having((error) => error.serviceId, 'serviceId', '180d')
            .having(
              (error) => error.characteristicId,
              'characteristicId',
              '2a37',
            )
            .having((error) => error.details, 'details', <String, Object?>{
              'platformCode': 'WriteFailed',
              'native': <String, Object>{
                'domain': 'CBATTErrorDomain',
                'code': 2,
              },
            }),
      ),
    );
  });

  test('readValue maps a context-only native state failure', () async {
    const channel = BasicMessageChannel<Object?>(
      readValueChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          channel,
          (_) async => <Object?>[
            'InvalidState',
            'The device disconnected.',
            null,
          ],
        );

    await expectLater(
      QuickBlueDarwin().readCharacteristicValue('device-a', '180d', '2a37'),
      throwsA(
        isA<QuickBlueException>()
            .having(
              (error) => error.code,
              'code',
              QuickBlueErrorCode.invalidState,
            )
            .having((error) => error.operation, 'operation', 'readValue')
            .having((error) => error.details, 'details', <String, Object?>{
              'platformCode': 'InvalidState',
            }),
      ),
    );
  });

  test('setNotifiable maps CoreBluetooth security errors', () async {
    const channel = BasicMessageChannel<Object?>(
      setNotifiableChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(channel, (_) async {
          return <Object?>[
            'SetNotifiableFailed',
            'authentication required',
            <String, Object>{'domain': 'CBATTErrorDomain', 'code': 5},
          ];
        });

    await expectLater(
      QuickBlueDarwin().setNotifiable(
        'device-a',
        '180d',
        '2a37',
        BleInputProperty.notification,
      ),
      throwsA(
        isA<QuickBlueSecurityException>()
            .having(
              (error) => error.reason,
              'reason',
              QuickBlueSecurityErrorReason.insufficientAuthentication,
            )
            .having((error) => error.operation, 'operation', 'setNotifiable'),
      ),
    );
  });

  for (final testCase
      in const <
        ({String domain, int code, QuickBlueSecurityErrorReason reason})
      >[
        (
          domain: 'CBATTErrorDomain',
          code: 5,
          reason: QuickBlueSecurityErrorReason.insufficientAuthentication,
        ),
        (
          domain: 'CBATTErrorDomain',
          code: 12,
          reason: QuickBlueSecurityErrorReason.insufficientEncryptionKeySize,
        ),
        (
          domain: 'CBATTErrorDomain',
          code: 15,
          reason: QuickBlueSecurityErrorReason.insufficientEncryption,
        ),
        (
          domain: 'CBErrorDomain',
          code: 15,
          reason: QuickBlueSecurityErrorReason.encryptionTimedOut,
        ),
        (
          domain: 'CBErrorDomain',
          code: 14,
          reason: QuickBlueSecurityErrorReason.peerRemovedPairingInformation,
        ),
      ]) {
    test(
      'writeValue maps ${testCase.domain} ${testCase.code} to security error',
      () async {
        const channel = BasicMessageChannel<Object?>(
          writeValueChannelName,
          messages.QuickBlueApi.pigeonChannelCodec,
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(channel, (message) async {
              return <Object?>[
                'WriteFailed',
                'security failure',
                <String, Object>{
                  'domain': testCase.domain,
                  'code': testCase.code,
                },
              ];
            });

        await expectLater(
          QuickBlueDarwin().writeValue(
            'device-a',
            '180d',
            '2a37',
            Uint8List.fromList(<int>[0x01]),
            BleOutputProperty.withResponse,
          ),
          throwsA(
            isA<QuickBlueSecurityException>()
                .having((error) => error.reason, 'reason', testCase.reason)
                .having(
                  (error) => error.nativeDomain,
                  'nativeDomain',
                  testCase.domain,
                )
                .having(
                  (error) => error.nativeCode,
                  'nativeCode',
                  testCase.code,
                )
                .having((error) => error.operation, 'operation', 'writeValue')
                .having((error) => error.deviceId, 'deviceId', 'device-a')
                .having((error) => error.serviceId, 'serviceId', '180d')
                .having(
                  (error) => error.characteristicId,
                  'characteristicId',
                  '2a37',
                ),
          ),
        );
      },
    );
  }

  test('managed write retries a recoverable security failure once', () async {
    var callCount = 0;
    const channel = BasicMessageChannel<Object?>(
      writeValueChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(channel, (_) async {
          callCount++;
          if (callCount == 1) {
            return <Object?>[
              'WriteFailed',
              'authentication required',
              <String, Object>{'domain': 'CBATTErrorDomain', 'code': 5},
            ];
          }
          return <Object?>[null];
        });

    await QuickBlueDarwin()
        .device('device-a')
        .writeValue(
          '180d',
          '2a37',
          Uint8List.fromList(<int>[1]),
          BleOutputProperty.withResponse,
        );

    expect(callCount, 2);
  });

  test('readCharacteristicValue returns the native callback value', () async {
    const channel = BasicMessageChannel<Object?>(
      readValueChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          channel,
          (_) async => <Object?>[
            Uint8List.fromList(<int>[3, 4]),
          ],
        );

    expect(
      await QuickBlueDarwin().readCharacteristicValue(
        'device-a',
        '180d',
        '2a37',
      ),
      Uint8List.fromList(<int>[3, 4]),
    );
  });

  test('flutter API callbacks surface shared event streams', () async {
    const channel = BasicMessageChannel<Object?>(
      isBluetoothAvailableChannelName,
      messages.QuickBlueApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          channel,
          (_) async => <Object?>[true],
        );

    final platform = QuickBlueDarwin();
    await platform.isBluetoothAvailable();

    final connection = platform.connectionStateStream.first;
    final service = platform.serviceDiscoveryStream.first;
    final serviceComplete = platform.serviceDiscoveryCompleteStream.first;
    final gattChange = platform.gattServiceChangedStream.first;
    final value = platform.characteristicValueStream.first;

    await _sendFlutterApiMessage(
      'onConnectionStateChange',
      messages.PlatformConnectionStateChange(
        deviceId: 'device-a',
        state: messages.PlatformConnectionState.connected,
        gattStatus: messages.PlatformGattStatus.success,
      ),
    );
    await _sendFlutterApiMessage(
      'onServiceDiscovered',
      messages.PlatformServiceDiscovered(
        deviceId: 'device-a',
        serviceUuid: 'service-a',
        characteristics: <messages.PlatformCharacteristic>[
          messages.PlatformCharacteristic(
            uuid: 'characteristic-a',
            canRead: true,
            canWriteWithResponse: false,
            canWriteWithoutResponse: true,
            canNotify: true,
            canIndicate: false,
          ),
        ],
      ),
    );
    await _sendFlutterApiMessage('onServiceDiscoveryComplete', 'device-a');
    await _sendFlutterApiMessage(
      'onGattServicesChanged',
      messages.PlatformGattServiceChange(
        deviceId: 'device-a',
        invalidatedServiceUuids: const <String>['service-a'],
      ),
    );
    await _sendFlutterApiMessage(
      'onCharacteristicValueChanged',
      messages.PlatformCharacteristicValueChanged(
        deviceId: 'device-a',
        serviceUuid: 'service-a',
        characteristicId: 'characteristic-a',
        value: Uint8List.fromList(<int>[1, 2, 3]),
      ),
    );

    expect(
      await connection,
      BluetoothConnectionStateChange(
        deviceId: 'device-a',
        state: BlueConnectionState.connected,
        status: BleStatus.success,
      ),
    );
    expect(
      await service,
      BluetoothService(
        deviceId: 'device-a',
        uuid: 'service-a',
        characteristics: const <String>['characteristic-a'],
        characteristicDetails: <BluetoothCharacteristicInfo>[
          BluetoothCharacteristicInfo(
            uuid: 'characteristic-a',
            canRead: true,
            canWriteWithoutResponse: true,
            canNotify: true,
          ),
        ],
      ),
    );
    expect(await serviceComplete, 'device-a');
    expect(
      await gattChange,
      BluetoothGattServiceChange(
        deviceId: 'device-a',
        invalidatedServiceUuids: const <String>['service-a'],
      ),
    );
    expect(
      await value,
      BluetoothCharacteristicValue(
        deviceId: 'device-a',
        serviceId: 'service-a',
        characteristicId: 'characteristic-a',
        value: Uint8List.fromList(<int>[1, 2, 3]),
      ),
    );
  });
}

Future<void> _sendFlutterApiMessage(String method, Object argument) async {
  final data = messages.QuickBlueFlutterApi.pigeonChannelCodec.encodeMessage(
    <Object?>[argument],
  );
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        'dev.flutter.pigeon.quick_blue_darwin.QuickBlueFlutterApi.$method',
        data,
        (_) {},
      );
  await pumpEventQueue();
}

void _mockEventChannel(String channelName, List<Object?> events) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler(channelName, (ByteData? message) async {
        if (message == null) {
          return null;
        }

        final methodCall = messages.pigeonMethodCodec.decodeMethodCall(message);
        if (methodCall.method == 'listen') {
          for (final event in events) {
            await TestDefaultBinaryMessengerBinding
                .instance
                .defaultBinaryMessenger
                .handlePlatformMessage(
                  channelName,
                  messages.pigeonMethodCodec.encodeSuccessEnvelope(event),
                  (_) {},
                );
          }
          return messages.pigeonMethodCodec.encodeSuccessEnvelope(null);
        }

        if (methodCall.method == 'cancel') {
          return messages.pigeonMethodCodec.encodeSuccessEnvelope(null);
        }

        fail('Unexpected method call for $channelName: ${methodCall.method}');
      });
}

final class _RestorationRecordingObserver
    implements QuickBlueObserver, QuickBlueDarwinRestorationObserver {
  final events = <QuickBlueDarwinRestorationEvent>[];

  @override
  QuickBlueOperationObservation? onOperationStarted(
    QuickBlueOperation operation,
  ) => null;

  @override
  void onDarwinStateRestored(QuickBlueDarwinRestorationEvent event) {
    events.add(event);
  }
}
