import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart';

import '../domain/payment_app.dart';

enum UpiDiscoveryState {
  /// Android hasn't answered yet.
  checking,

  /// [UpiDiscovery.apps] is what Android said. It can be empty.
  ready,

  /// Android couldn't be asked, so nothing is known about what is installed.
  unavailable,

  /// iOS and browsers don't let an app list other apps.
  unsupported,
}

/// Finds the apps on this phone, including bank apps, that can open a UPI payment link.
///
/// It only says what is installed. Whether an app's alerts can be read is up to `AlertParser`, and
/// what the person picked is kept elsewhere, so a refresh can never change either. The list stays
/// in memory. `UpiAppsChannel` in Kotlin is the other end.
class UpiDiscovery extends ChangeNotifier {
  UpiDiscovery({required bool supported})
    : _state = supported ? UpiDiscoveryState.checking : UpiDiscoveryState.unsupported;

  static const channel = MethodChannel('paisapilot/upi_apps');
  static const _timeout = Duration(seconds: 4);

  UpiDiscoveryState _state;
  UpiDiscoveryState get state => _state;

  List<PaymentApp> _apps = const [];

  /// One for each app, in Android's order. Empty unless [state] is ready.
  List<PaymentApp> get apps => _apps;

  int _revision = 0;

  /// Asks Android again. If several calls overlap, the newest one decides.
  Future<void> refresh() async {
    if (_state == UpiDiscoveryState.unsupported) return;
    final revision = ++_revision;
    List<PaymentApp>? found;
    try {
      final reply = await channel.invokeListMethod<Object?>('installed').timeout(_timeout);
      if (reply != null) found = _read(reply);
    } on Object {
      // Reported as unavailable. The error isn't kept, because it could name an app.
    }
    if (revision != _revision) return;
    _state = found == null ? UpiDiscoveryState.unavailable : UpiDiscoveryState.ready;
    _apps = found ?? const [];
    notifyListeners();
  }

  @override
  void dispose() {
    _revision++;
    super.dispose();
  }

  static List<PaymentApp> _read(List<Object?> reply) {
    final apps = <String, PaymentApp>{};
    for (final row in reply) {
      if (row is! Map<Object?, Object?>) continue;
      final package = row['package'];
      // An app whose name can't be shown is still on the phone.
      final app = PaymentApp.of(package, row['label']) ?? PaymentApp.of(package, package);
      if (app != null) apps.putIfAbsent(app.package, () => app);
    }
    return List<PaymentApp>.unmodifiable(apps.values);
  }
}
