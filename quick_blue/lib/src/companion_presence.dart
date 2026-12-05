import 'dart:async';
import 'dart:ui';

import 'messages.g.dart' as messages;

/// A companion device coming into or going out of range.
class CompanionPresenceEvent {
  const CompanionPresenceEvent({
    required this.associationId,
    required this.deviceId,
    required this.present,
  });

  final int associationId;

  /// The device's Bluetooth address in lowercase, if the association has one.
  final String? deviceId;
  final bool present;

  @override
  String toString() =>
      'CompanionPresenceEvent($associationId, $deviceId, present: $present)';
}

/// Android only, API 33 and up: Android's companion device presence, which
/// tells the app when an associated device comes into or goes out of range,
/// and starts the app's process for it if it isn't running.
///
/// While an app engine listens to [events], they go to it. Otherwise a
/// device coming into range starts a background engine that runs the entry
/// point set with [setBackgroundEntryPoint]; that entry point listens to
/// [events] too, and calls [stopBackgroundEngine] when it is done. An app
/// engine that starts listening takes over from a running background engine,
/// which is stopped, and is told which devices are present.
class CompanionPresence {
  CompanionPresence._();

  static final _api = messages.QuickBlueApi();

  static Future<bool> isSupported() => _api.isCompanionPresenceSupported();

  static Future<void> startObserving(int associationId) =>
      _api.companionStartObservingPresence(associationId);

  static Future<void> stopObserving(int associationId) =>
      _api.companionStopObservingPresence(associationId);

  /// [entryPoint] must be a top-level or static function annotated with
  /// `@pragma('vm:entry-point')`. Null removes it, so presence no longer
  /// starts a background engine.
  static Future<void> setBackgroundEntryPoint(
    Future<void> Function()? entryPoint,
  ) {
    if (entryPoint == null) return _api.companionSetPresenceEntryPoint(null);
    final handle = PluginUtilities.getCallbackHandle(entryPoint);
    if (handle == null) {
      throw ArgumentError.value(
        entryPoint,
        'entryPoint',
        'must be a top-level or static function',
      );
    }
    return _api.companionSetPresenceEntryPoint(handle.toRawHandle());
  }

  static Stream<CompanionPresenceEvent> get events => _events.stream;

  static final StreamController<CompanionPresenceEvent> _events =
      StreamController.broadcast(
        onListen: () {
          messages.QuickBlueCompanionPresenceApi.setUp(
            _PresenceApi(_events.add),
          );
          _api.companionListenPresence().ignore();
        },
      );

  static Future<void> stopBackgroundEngine() =>
      _api.companionStopBackgroundEngine();
}

class _PresenceApi extends messages.QuickBlueCompanionPresenceApi {
  _PresenceApi(this._onPresence);

  final void Function(CompanionPresenceEvent) _onPresence;

  @override
  void onCompanionPresence(messages.PlatformCompanionPresence presence) {
    _onPresence(
      CompanionPresenceEvent(
        associationId: presence.associationId,
        deviceId: presence.deviceId,
        present: presence.present,
      ),
    );
  }
}
