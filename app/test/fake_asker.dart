import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/ask_what_for.dart';

/// Android's side of the question about a payment: what is showing, and the person's taps.
class FakeAsker {
  FakeAsker() {
    _messenger.setMockMethodCallHandler(AskWhatFor.channel, _onCall);
    addTearDown(() => _messenger.setMockMethodCallHandler(AskWhatFor.channel, null));
  }

  static TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  var on = false;
  var allowed = true;

  /// Those that made a sound.
  var shows = 0;
  final shown = <String, Map<String, Object?>>{};

  Future<Object?> _onCall(MethodCall call) async {
    switch (call.method) {
      case 'status':
        return {'on': on, 'allowed': allowed, 'showing': shown.keys.toList()};
      case 'turnOn':
        on = true;
      case 'turnOff':
        on = false;
        shown.clear();
      case 'show':
        final args = (call.arguments as Map).cast<String, Object?>();
        shown[args['id']! as String] = args;
        if (args['quiet'] != true) shows++;
      case 'cancel':
        shown.remove(call.arguments);
      default:
        throw MissingPluginException();
    }
    return null;
  }

  List<String> _codes(String id, String list) => [
    for (final each in shown[id]![list]! as List<Object?>) (each! as Map)['code'] as String,
  ];
  List<String> choices(String id) => _codes(id, 'choices');
  List<String> actions(String id) => _codes(id, 'actions');

  Future<void> answer(String id, String code, [String? value]) async {
    const codec = StandardMethodCodec();
    ByteData? reply;
    await _messenger.handlePlatformMessage(
      AskWhatFor.channel.name,
      codec.encodeMethodCall(MethodCall('answer', {'id': id, 'code': code, 'value': value})),
      (data) => reply = data,
    );
    await pumpEventQueue();
    codec.decodeEnvelope(reply!);
  }
}
