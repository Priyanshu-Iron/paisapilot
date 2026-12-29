import 'dart:ui' show AppLifecycleState;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/capture/device_capture.dart';

const phonePe = 'com.phonepe.app';
const paytm = 'net.one97.paytm';
const googlePay = 'com.google.android.apps.nbu.paisa.user';
const kotak811 = 'com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge';

/// Stands in for the Kotlin side of the capture channel, which only exists on a phone.
class FakeAndroid {
  FakeAndroid() {
    _messenger.setMockMethodCallHandler(DeviceCapture.channel, _answer);
    addTearDown(() => _messenger.setMockMethodCallHandler(DeviceCapture.channel, null));
  }

  static final _messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  var access = false;
  var connected = false;
  var paused = false;
  var missed = 0;
  var earlierMissed = 0;
  var hidden = 0;
  var unsaved = false;
  var canForget = true;
  var statusAvailable = true;
  var sourceFails = false;
  Future<void>? statusGate;
  Future<void>? sourceGate;
  Future<void>? forgetGate;
  var _attempt = 0;
  String? _source;
  var hasSettings = true;
  var chosen = <String>{};
  var installed = AlertParser.platforms.keys.toSet();

  /// Every call the app made, in order.
  final calls = <String>[];

  Future<Object?> _answer(MethodCall call) async {
    calls.add(call.method);
    switch (call.method) {
      case 'valid':
        return call.arguments == _attempt &&
            access &&
            connected &&
            !paused &&
            chosen.contains(_source);
      case 'status':
        await statusGate;
        if (!statusAvailable) throw PlatformException(code: 'unavailable');
      case 'ready':
        return null;
      case 'openAccessSettings':
        return hasSettings;
      case 'setSource':
        await sourceGate;
        if (sourceFails) throw PlatformException(code: 'unavailable');
        final change = call.arguments as Map<Object?, Object?>;
        final source = change['source']! as String;
        change['on'] == true ? chosen.add(source) : chosen.remove(source);
      case 'setPaused':
        paused = call.arguments as bool;
      case 'forgetMissed':
        missed = earlierMissed = hidden = 0;
      case 'forget':
        await forgetGate;
        _attempt++;
        if (!canForget) return false;
        chosen = {};
        paused = false;
        return true;
    }
    return {
      'access': access,
      'connected': connected,
      'paused': paused,
      'chosen': chosen.toList(),
      'installed': installed.toList(),
      'missed': missed,
      'earlierMissed': earlierMissed,
      'hidden': hidden,
      'unsaved': unsaved,
    };
  }

  /// Sends one alert to the app and returns its reply. Throws if the app didn't save it.
  Future<Object?> deliver(
    String body, {
    String id = 'n1',
    String source = phonePe,
    String title = '',
    String expanded = '',
    int? staleAttempt,
    required DateTime at,
  }) {
    if (staleAttempt == null) {
      if (!access || !connected || paused || !chosen.contains(source)) return Future.value();
      _source = source;
    }
    return _send('alert', {
      'attempt': staleAttempt ?? ++_attempt,
      'expanded': expanded,
      'id': id,
      'source': source,
      'title': title,
      'body': body,
      'postedAtMs': at.millisecondsSinceEpoch,
    });
  }

  /// Tells the app that access or the connection changed.
  Future<Object?> tellChanged() => _send('changed');

  /// Moves the app to another state, as leaving and returning to it does.
  Future<void> sendLifecycle(AppLifecycleState state) => _messenger.handlePlatformMessage(
    SystemChannels.lifecycle.name,
    SystemChannels.lifecycle.codec.encodeMessage('$state'),
    (_) {},
  );

  Future<Object?> _send(String method, [Object? arguments]) async {
    const codec = StandardMethodCodec();
    final reply = await _messenger.handlePlatformMessage(
      DeviceCapture.channel.name,
      codec.encodeMethodCall(MethodCall(method, arguments)),
      (_) {},
    );
    if (reply == null) throw MissingPluginException();
    return codec.decodeEnvelope(reply);
  }
}
