import 'package:flutter/foundation.dart' show ChangeNotifier;

/// Something outside the app that opens the recorder when it is tapped.
mixin OneTap on ChangeNotifier {
  var _tapped = false;

  void tapped() {
    _tapped = true;
    notifyListeners();
  }

  /// True once for each tap, so it opens the recorder once.
  bool takeTap() {
    final was = _tapped;
    _tapped = false;
    return was;
  }
}
