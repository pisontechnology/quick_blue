import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_blue/quick_blue.dart';
import 'package:quick_blue/src/messages.g.dart' as messages;

const _hostChannelPrefix = 'dev.flutter.pigeon.quick_blue.QuickBlueApi';
const _presenceChannel =
    'dev.flutter.pigeon.quick_blue.QuickBlueEventApi.companionPresence';

const _hostMethods = <String>[
  'isCompanionAssociationSupported',
  'companionStartObservingPresence',
  'companionStopObservingPresence',
  'companionSetPresenceEntryPoint',
  'companionStopBackgroundEngine',
];

@pragma('vm:entry-point')
Future<void> _backgroundEntryPoint() async {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final binaryMessenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, List<Object?>> hostCalls;

  setUp(() {
    hostCalls = <String, List<Object?>>{};
    for (final method in _hostMethods) {
      binaryMessenger.setMockDecodedMessageHandler<Object?>(
        BasicMessageChannel<Object?>(
          '$_hostChannelPrefix.$method',
          messages.QuickBlueApi.pigeonChannelCodec,
        ),
        (message) async {
          hostCalls.putIfAbsent(method, () => <Object?>[]).add(message);
          return <Object?>[method == 'isCompanionAssociationSupported'];
        },
      );
    }
  });

  tearDown(() {
    for (final method in _hostMethods) {
      binaryMessenger.setMockDecodedMessageHandler<Object?>(
        BasicMessageChannel<Object?>(
          '$_hostChannelPrefix.$method',
          messages.QuickBlueApi.pigeonChannelCodec,
        ),
        null,
      );
    }
    binaryMessenger.setMockMessageHandler(_presenceChannel, null);
  });

  test('reports support wherever companion association is supported', () async {
    expect(await CompanionPresence.isSupported(), isTrue);
    expect(hostCalls.keys, <String>['isCompanionAssociationSupported']);
  });

  test('starts and stops observing an association', () async {
    await CompanionPresence.startObserving(7);
    await CompanionPresence.stopObserving(7);

    expect(hostCalls['companionStartObservingPresence'], <Object?>[
      <Object?>[7],
    ]);
    expect(hostCalls['companionStopObservingPresence'], <Object?>[
      <Object?>[7],
    ]);
  });

  test('stores the background entry point as a callback handle', () async {
    await CompanionPresence.setBackgroundEntryPoint(_backgroundEntryPoint);
    await CompanionPresence.setBackgroundEntryPoint(null);

    expect(hostCalls['companionSetPresenceEntryPoint'], <Object?>[
      <Object?>[
        PluginUtilities.getCallbackHandle(_backgroundEntryPoint)!.toRawHandle(),
      ],
      <Object?>[null],
    ]);
  });

  test('rejects a background entry point without a callback handle', () {
    Future<void> closure() async {}

    expect(
      () => CompanionPresence.setBackgroundEntryPoint(closure),
      throwsArgumentError,
    );
    expect(hostCalls, isEmpty);
  });

  test('asks the plugin to stop the background engine', () async {
    await CompanionPresence.stopBackgroundEngine();

    expect(hostCalls['companionStopBackgroundEngine'], <Object?>[null]);
  });

  test('maps presence and listens natively while subscribed', () async {
    final nativeCalls = <String>[];
    binaryMessenger.setMockMessageHandler(_presenceChannel, (message) async {
      final call = messages.pigeonMethodCodec.decodeMethodCall(message);
      nativeCalls.add(call.method);
      if (call.method == 'listen') {
        for (final presence in <messages.PlatformCompanionPresence>[
          messages.PlatformCompanionPresence(
            associationId: 7,
            deviceId: 'aa:bb:cc:dd:ee:01',
            present: true,
          ),
          messages.PlatformCompanionPresence(associationId: 8, present: false),
        ]) {
          await binaryMessenger.handlePlatformMessage(
            _presenceChannel,
            messages.pigeonMethodCodec.encodeSuccessEnvelope(presence),
            (_) {},
          );
        }
      }
      return messages.pigeonMethodCodec.encodeSuccessEnvelope(null);
    });

    final received = <CompanionPresenceEvent>[];
    final first = CompanionPresence.events.listen(received.add);
    final second = CompanionPresence.events.listen((_) {});
    await pumpEventQueue();

    expect(received.map((event) => event.toString()), <String>[
      'CompanionPresenceEvent(7, aa:bb:cc:dd:ee:01, present: true)',
      'CompanionPresenceEvent(8, null, present: false)',
    ]);

    await first.cancel();
    expect(nativeCalls, <String>['listen']);
    await second.cancel();
    await pumpEventQueue();
    expect(nativeCalls, <String>['listen', 'cancel']);
  });
}
