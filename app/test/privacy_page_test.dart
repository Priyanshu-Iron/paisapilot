import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/privacy_page.dart';

void main() {
  test('the website has the same policy as the app', () {
    expect(
      File('../site/public/privacy/index.html').readAsStringSync(),
      privacyPage(),
      reason: 'run `dart run tool/privacy_page.dart` in app/',
    );
  });
}
