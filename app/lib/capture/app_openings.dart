import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What a widget or a question about a payment asked the app to show.
class AppOpening {
  const AppOpening(this.to, {this.id, this.code, this.value});

  /// One of today, save, review, add, entry and answer.
  final String to;

  /// The entry, for the last two.
  final String? id;

  /// What the person answered. See `AskWhatFor`.
  final String? code;
  final String? value;
}

/// Taps outside the app that open it at a certain place. `OpenChannel` in Kotlin keeps each one
/// until the ledger is open, and is asked for it once.
class AppOpenings extends ChangeNotifier {
  AppOpenings();

  static const channel = MethodChannel('paisapilot/open');

  AppOpening? _next;

  Future<void> start() async {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'opened') await _take();
    });
    await _take();
  }

  Future<void> _take() async {
    try {
      final tap = await channel.invokeMapMethod<String, Object?>('take');
      if (tap case {'to': final String to}) {
        _next = AppOpening(
          to,
          id: tap['id'] as String?,
          code: tap['code'] as String?,
          value: tap['value'] as String?,
        );
        notifyListeners();
      }
    } on Object {
      // The app opens at Today.
    }
  }

  /// Gives each tap once.
  AppOpening? take() {
    final next = _next;
    _next = null;
    return next;
  }
}
