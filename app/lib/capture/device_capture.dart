import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart';

import '../app/ledger_controller.dart';

/// What Android last said about reading payment alerts.
class CaptureStatus {
  const CaptureStatus({
    required this.access,
    required this.connected,
    required this.paused,
    required this.chosen,
    required this.installed,
    required this.missed,
    required this.unsaved,
    required this.stalled,
  });

  factory CaptureStatus.fromMap(Map<String, Object?> map) {
    Set<String> apps(String name) => (map[name]! as List<Object?>).cast<String>().toSet();
    return CaptureStatus(
      access: map['access']! as bool,
      connected: map['connected']! as bool,
      paused: map['paused']! as bool,
      chosen: apps('chosen'),
      installed: apps('installed'),
      missed: map['missed']! as int,
      unsaved: map['unsaved'] == true,
      stalled: map['stalled'] == true,
    );
  }

  /// The person has given PaisaPilot notification access in Android's settings.
  final bool access;

  /// Android is passing notifications on. This can lag behind [access].
  final bool connected;
  final bool paused;

  /// Package names of the apps the person switched on.
  final Set<String> chosen;
  final Set<String> installed;

  final bool unsaved;
  final bool stalled;

  String? get saveWarning {
    if (stalled) {
      return 'An alert couldn’t be saved. Check storage and add missing payments by hand.';
    }
    if (unsaved) return 'Some alerts haven’t been saved. Retrying briefly.';
    return null;
  }

  /// Alerts dropped, expired or rejected in this session.
  final int missed;
}

/// Passes payment alerts from Android's notification listener to the ledger. Android only.
///
/// Kotlin checks consent before reading and again before the ordered ledger write.
class DeviceCapture extends ChangeNotifier {
  DeviceCapture(this._controller);

  static const channel = MethodChannel('paisapilot/capture');

  final LedgerController _controller;
  CaptureStatus? _status;

  /// Null until Android has answered.
  CaptureStatus? get status => _status;

  static const _timeout = Duration(seconds: 4);
  int _revision = 0;
  bool _erasing = false;

  void _publish(CaptureStatus? status) {
    _status = status;
    notifyListeners();
  }

  Future<void> start() async {
    if (_erasing) return;
    channel.setMethodCallHandler(_onCall);
    try {
      await channel.invokeMethod<void>('ready').timeout(_timeout);
      await refresh();
    } on Object {
      _publish(null);
    }
  }

  Future<void> refresh() => _ask('status');

  Future<void> choose(String source, {required bool on}) =>
      _ask('setSource', {'source': source, 'on': on});

  Future<void> setPaused(bool on) => _ask('setPaused', on);

  /// Native acknowledgement is independent of status. Already-started saves precede
  /// eraseAll on the controller's write queue. Later deliveries need a live native token.
  Future<void> forget({bool eraseLedger = false}) async {
    if (_erasing) throw const CaptureEraseFailed();
    _erasing = true;
    _revision++;
    try {
      try {
        final cleared = await channel.invokeMethod<bool>('forget').timeout(_timeout);
        if (cleared != true) throw const CaptureEraseFailed();
      } on Object {
        _publish(null);
        throw const CaptureEraseFailed();
      }
      if (eraseLedger) await _controller.eraseAll();
    } finally {
      _erasing = false;
    }
    await refresh();
  }

  Future<bool> openAccessSettings() async {
    try {
      return await channel.invokeMethod<bool>('openAccessSettings').timeout(_timeout) ?? false;
    } on Object {
      _publish(null);
      return false;
    }
  }

  Future<void> _ask(String method, [Object? arguments]) async {
    if (_erasing) return;
    final revision = ++_revision;
    try {
      final reply = await channel
          .invokeMapMethod<String, Object?>(method, arguments)
          .timeout(_timeout);
      if (revision == _revision) _publish(CaptureStatus.fromMap(reply!));
    } on Object {
      if (revision == _revision) _publish(null);
    }
  }

  Future<void> _onCall(MethodCall call) => switch (call.method) {
    'alert' => _record(call.arguments),
    'changed' => refresh(),
    _ => throw MissingPluginException(),
  };

  Future<bool> _valid(int attempt) async {
    if (_erasing) return false;
    final valid = await channel.invokeMethod<bool>('valid', attempt).timeout(_timeout);
    return !_erasing && valid == true;
  }

  Future<void> _record(Object? payload) async {
    if (_erasing) return;
    if (payload case {
      'attempt': final int attempt,
      'id': final String id,
      'source': final String source,
      'postedAtMs': final int time,
      'title': final String title,
      'body': final String body,
      'expanded': final String expanded,
    }) {
      try {
        await _controller.captureAlert(
          source: source,
          texts: [title, body, expanded],
          receivedAt: DateTime.fromMillisecondsSinceEpoch(time, isUtc: true),
          deliveryId: id,
          mayBeReused: true,
          stillAllowed: () => _valid(attempt),
        );
        return;
      } on Object {
        // Never echo an exception that may quote the payment.
        throw PlatformException(code: 'not_saved');
      }
    }
    throw PlatformException(code: 'rejected');
  }
}

class CaptureEraseFailed implements Exception {
  const CaptureEraseFailed();
}
