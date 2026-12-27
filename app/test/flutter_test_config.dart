import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/ui/theme.dart' show otherScripts;

/// Lays out tests with the font the app ships, so wrapping and overflow match a real screen.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final loader = FontLoader('Noto Sans');
  for (final weight in ['Regular', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/NotoSans-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
  // A phone brings its own fonts for these. The ones the web demo loads are close to them.
  for (final script in ['Devanagari', ...otherScripts]) {
    final bytes = File('assets/demo/NotoSans$script-Regular.ttf').readAsBytesSync();
    await (FontLoader(
      'Noto Sans $script',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
  await testMain();
}
