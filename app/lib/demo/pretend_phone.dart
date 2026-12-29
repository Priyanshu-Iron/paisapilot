import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;

import '../capture/alert_parser.dart';
import '../capture/device_capture.dart';
import '../discovery/upi_discovery.dart';

/// Answers the app's two platform channels the way Android would, with nothing behind them.
///
/// The app's own capture and discovery code runs unchanged on top of this. The apps, the access
/// and the alerts are all made up, and nothing here can reach the device.
class PretendPhone extends ChangeNotifier {
  static const _codec = StandardMethodCodec();

  /// Three apps whose alerts PaisaPilot can read, and a made-up bank it can't.
  static const installed = [
    {'package': 'com.phonepe.app', 'label': 'PhonePe'},
    {'package': 'com.google.android.apps.nbu.paisa.user', 'label': 'Google Pay'},
    {'package': 'net.one97.paytm', 'label': 'Paytm'},
    {'package': 'com.example.samplebank', 'label': 'Sample Bank'},
  ];

  /// Shows the pretend notification access page. Set by whoever draws it.
  void Function()? onOpenSettings;

  var _access = false;
  var _paused = false;
  var _chosen = <String>{};
  var _attempt = 0;
  var _alerts = 0;
  String? _source;

  bool get access => _access;

  /// Whether PaisaPilot would be handed an alert from [source] now.
  bool reads(String source) => _access && !_paused && _chosen.contains(source);

  /// The app the next sample alert comes from: one the person turned on, or PhonePe.
  String get alertSource =>
      AlertParser.platforms.keys.where(_chosen.contains).firstOrNull ?? 'com.phonepe.app';

  Future<void> setAccess(bool on) async {
    _access = on;
    _attempt++;
    notifyListeners();
    await _call('changed');
  }

  /// Does in one step what the person would do in PaisaPilot and Android's settings.
  Future<void> allow(String source) {
    _chosen = {..._chosen, source};
    _paused = false;
    return setAccess(true);
  }

  /// Posts a payment alert. PaisaPilot sees it only if it [reads] that app.
  Future<void> post(String text, {required String source, required DateTime at}) async {
    if (!reads(source)) return;
    _source = source;
    await _call('alert', {
      'attempt': ++_attempt,
      'id': 'sample-alert-${++_alerts}',
      'source': source,
      'postedAtMs': at.millisecondsSinceEpoch,
      'title': '',
      'body': text,
      'expanded': '',
    });
  }

  /// A phone PaisaPilot was never installed on.
  void reset() {
    _access = _paused = false;
    _chosen = {};
    _attempt++;
    _source = null;
    notifyListeners();
  }

  /// Answers one call on either channel.
  Future<Object?> answer(MethodCall call) async {
    switch (call.method) {
      case 'installed':
        return installed;
      case 'ready':
        return null;
      case 'valid':
        return call.arguments == _attempt && _source != null && reads(_source!);
      case 'openAccessSettings':
        onOpenSettings?.call();
        return onOpenSettings != null;
      case 'forget':
        _chosen = {};
        _paused = false;
        _attempt++;
        notifyListeners();
        return true;
      case 'setSource':
        final change = call.arguments as Map<Object?, Object?>;
        final (source, on) = (change['source']! as String, change['on'] == true);
        _chosen = on ? {..._chosen, source} : _chosen.difference({source});
        _attempt++;
        notifyListeners();
      case 'setPaused':
        _paused = call.arguments as bool;
        _attempt++;
        notifyListeners();
      case 'status':
        break;
      default:
        throw MissingPluginException();
    }
    return {
      'access': _access,
      'connected': _access,
      'paused': _paused,
      'chosen': _chosen.toList(),
      'installed': [
        for (final app in installed)
          if (AlertParser.platforms.containsKey(app['package'])) app['package'],
      ],
      'missed': 0,
      'earlierMissed': 0,
      'unsaved': false,
      'stalled': false,
    };
  }

  /// Calls the app, as Kotlin does. Throws if it reports a failure.
  static Future<void> _call(String method, [Object? arguments]) async {
    final reply = Completer<ByteData?>();
    ServicesBinding.instance.channelBuffers.push(
      DeviceCapture.channel.name,
      _codec.encodeMethodCall(MethodCall(method, arguments)),
      reply.complete,
    );
    if (await reply.future case final data?) _codec.decodeEnvelope(data);
  }
}

/// Runs the app with [phone] where Android would be.
class PretendPhoneBinding extends WidgetsFlutterBinding {
  PretendPhoneBinding(this.phone);
  final PretendPhone phone;

  @override
  BinaryMessenger createBinaryMessenger() =>
      _PretendMessenger(super.createBinaryMessenger(), phone);
}

class _PretendMessenger implements BinaryMessenger {
  _PretendMessenger(this._real, this._phone);
  final BinaryMessenger _real;
  final PretendPhone _phone;

  static final _channels = {DeviceCapture.channel.name, UpiDiscovery.channel.name};

  @override
  Future<ByteData?>? send(String channel, ByteData? message) =>
      _channels.contains(channel) ? _answer(message) : _real.send(channel, message);

  Future<ByteData?> _answer(ByteData? message) async {
    const codec = PretendPhone._codec;
    try {
      return codec.encodeSuccessEnvelope(await _phone.answer(codec.decodeMethodCall(message)));
    } on MissingPluginException {
      return null;
    }
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) =>
      _real.setMessageHandler(channel, handler);

  @override
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    PlatformMessageResponseCallback? callback,
  ) =>
      // ignore: deprecated_member_use
      _real.handlePlatformMessage(channel, data, callback);
}
