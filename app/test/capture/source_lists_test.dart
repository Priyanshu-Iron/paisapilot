import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/alert_parser.dart';

/// The same list is written in three places, because each side has to refuse the others by itself.
/// An app missing from one of them is an app whose alerts silently never arrive.
void main() {
  const main = 'android/app/src/main';

  test('Kotlin, Dart and the manifest name the same apps', () {
    final kotlin = File('$main/kotlin/io/github/priyanshuiron/paisapilot/capture/SourceFilter.kt')
        .readAsStringSync();
    final list = RegExp(r'supportedSources = setOf\(([^)]*)\)').firstMatch(kotlin)![1]!;
    final native = RegExp('"([^"]+)"').allMatches(list).map((m) => m[1]!).toList();
    final manifest = RegExp('<package android:name="([^"]+)"')
        .allMatches(File('$main/AndroidManifest.xml').readAsStringSync())
        .map((m) => m[1]!)
        .toList();
    expect(AlertParser.sources, hasLength(10));
    expect(native, unorderedEquals(AlertParser.sources));
    expect(manifest, unorderedEquals(AlertParser.sources));
  });

  test('every app has a name to show, and no message or mail app is listed', () {
    for (final source in AlertParser.sources) {
      expect(AlertParser.nameOf(source), isNotEmpty);
      expect(source, isNot(anyOf(contains('messaging'), contains('.gm'), contains('mms'))));
    }
    expect(AlertParser.nameOf('com.example.chat'), isNull);
  });
}
