import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart';

import 'one_tap.dart';

/// The Quick Settings tile, which opens the app at the recorder. `TileChannel` in Kotlin is the
/// other end. It exists only on Android.
class RecapTile extends ChangeNotifier with OneTap {
  RecapTile() {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'tapped') await _take();
    });
  }

  static const channel = MethodChannel('paisapilot/tile');

  /// Whether Android can be asked to add it. Before Android 13 the person has to.
  bool get canAdd => _canAdd;
  var _canAdd = false;

  /// Finds out whether the tile opened the app.
  Future<void> start() async {
    _canAdd = await _ask('canAdd') ?? false;
    await _take();
  }

  Future<void> _take() async {
    if (await _ask('take') ?? false) tapped();
  }

  /// Has Android ask the person. False if they said no, and null if Android couldn't ask.
  Future<bool?> add() => _ask('add');

  Future<bool?> _ask(String method) async {
    try {
      return await channel.invokeMethod<bool>(method);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
