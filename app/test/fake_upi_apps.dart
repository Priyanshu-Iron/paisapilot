import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';

/// Made-up package names, so that no test claims to know a real bank's.
const kotak = {'package': 'com.example.kotak', 'label': 'Kotak Bank'};
const hdfc = {'package': 'com.example.hdfc', 'label': 'HDFC Bank'};
const phonePeApp = {'package': 'com.phonepe.app', 'label': 'PhonePe'};
const paytmApp = {'package': 'net.one97.paytm', 'label': 'Paytm'};

/// Stands in for the Kotlin side of the UPI app channel, which only exists on a phone.
class FakeUpiApps {
  FakeUpiApps([this.reply = const <Object?>[]]) {
    _messenger.setMockMethodCallHandler(UpiDiscovery.channel, _answer);
    addTearDown(() => _messenger.setMockMethodCallHandler(UpiDiscovery.channel, null));
  }

  static final _messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// What Android says is installed. Anything can be put here to test a bad reply.
  Object? reply;
  var fails = false;

  /// Holds back the calls made while it is set.
  Completer<void>? gate;

  /// Every call the app made, in order.
  final calls = <String>[];

  Future<Object?> _answer(MethodCall call) async {
    calls.add(call.method);
    final (held, answer) = (gate, reply);
    if (fails) throw PlatformException(code: 'discovery_unavailable');
    await held?.future;
    return answer;
  }
}
