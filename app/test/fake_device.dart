import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/ui/brand.dart';
import 'package:paisapilot/ui/strings.dart';

/// The parts of a phone that the real entry point asks for: a private folder and secure storage.
/// Everything else, including the encrypted ledger, is the app's own.
class FakeDevice {
  FakeDevice._(this.folder);

  final Directory folder;

  /// What the Keystore or Keychain would hold.
  final secrets = <String, String>{};

  static const _s = Strings.english;

  static FakeDevice install(WidgetTester tester) {
    final folder = Directory.systemTemp.createTempSync('paisapilot_device');
    final device = FakeDevice._(folder);
    void answer(String channel, Future<Object?> Function(MethodCall) reply) => tester
        .binding
        .defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(channel), reply);
    answer('plugins.flutter.io/path_provider', (_) async => folder.path);
    answer('plugins.it_nomads.com/flutter_secure_storage', (call) async {
      final values = call.arguments as Map<Object?, Object?>;
      final key = values['key'] as String?;
      switch (call.method) {
        case 'read':
          return device.secrets[key];
        case 'write':
          device.secrets[key!] = values['value']! as String;
        case 'delete':
          device.secrets.remove(key);
      }
      return null;
    });
    tester.view
      ..physicalSize = const Size(392, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => folder.deleteSync(recursive: true));
    return device;
  }

  /// Lets real file and network work finish as well as animations.
  static Future<void> settle(WidgetTester tester, {bool Function()? until}) async {
    for (var i = 0; i < 1200; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
      if (i >= 6 && (until?.call() ?? true)) return;
    }
    fail('Nothing happened in time.');
  }

  static Future<void> tap(WidgetTester tester, Finder target, {bool Function()? until}) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settle(tester, until: until);
  }

  /// [onAiPage] runs on the page that asks how to use Sarvam, if this build has one.
  Future<void> passSetup(WidgetTester tester, {Future<void> Function()? onAiPage}) async {
    await settle(
      tester,
      until: () =>
          find.text(_s.getStarted).evaluate().isNotEmpty &&
          find.byType(LaunchScreen).evaluate().isEmpty,
    );
    await tap(tester, find.text(_s.getStarted));
    while (find.byTooltip(_s.settings).evaluate().isEmpty) {
      final next = [
        _s.useManual,
        _s.manualOnly,
        _s.continueManually,
        _s.aiContinue,
        _s.skipGoal,
      ].map(find.text).firstWhere((f) => f.evaluate().isNotEmpty);
      if (find.text(_s.aiTitle).evaluate().isNotEmpty) await onAiPage?.call();
      await tap(tester, next);
    }
  }

  Future<void> openSettings(WidgetTester tester) => tap(tester, find.byTooltip(_s.settings));
}
