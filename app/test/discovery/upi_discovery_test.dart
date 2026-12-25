import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/alert_parser.dart';
import 'package:paisapilot/discovery/upi_discovery.dart';

import '../fake_upi_apps.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeUpiApps android;
  late UpiDiscovery discovery;

  setUp(() {
    android = FakeUpiApps();
    discovery = UpiDiscovery(supported: true);
  });

  List<(String, String)> found() => [for (final app in discovery.apps) (app.package, app.name)];

  test('asks nothing until told to', () {
    expect(discovery.state, UpiDiscoveryState.checking);
    expect(android.calls, isEmpty);
  });

  test('lists payment and bank apps alike', () async {
    android.reply = [phonePeApp, kotak, hdfc];
    await discovery.refresh();
    expect(discovery.state, UpiDiscoveryState.ready);
    expect(found(), [
      ('com.phonepe.app', 'PhonePe'),
      ('com.example.kotak', 'Kotak Bank'),
      ('com.example.hdfc', 'HDFC Bank'),
    ]);
    expect(android.calls, ['installed']);
  });

  test('finding a bank app does not make its alerts readable', () async {
    android.reply = [kotak, hdfc];
    await discovery.refresh();
    expect(AlertParser.platforms.keys, hasLength(4));
    for (final app in discovery.apps) {
      expect(AlertParser.platforms, isNot(contains(app.package)));
    }
  });

  test('an app listed twice appears once', () async {
    android.reply = [
      kotak,
      hdfc,
      {...kotak, 'label': 'Kotak again'},
    ];
    await discovery.refresh();
    expect(found(), [('com.example.kotak', 'Kotak Bank'), ('com.example.hdfc', 'HDFC Bank')]);
  });

  test('finding none is not the same as failing to look', () async {
    await discovery.refresh();
    expect(discovery.state, UpiDiscoveryState.ready);
    expect(discovery.apps, isEmpty);
    android.fails = true;
    await discovery.refresh();
    expect(discovery.state, UpiDiscoveryState.unavailable);
    expect(discovery.apps, isEmpty);
  });

  test('a failure clears the old list and the next refresh recovers', () async {
    android.reply = [kotak];
    await discovery.refresh();
    android.fails = true;
    await discovery.refresh();
    expect(found(), isEmpty, reason: 'it may be out of date');
    android.fails = false;
    await discovery.refresh();
    expect(found(), [('com.example.kotak', 'Kotak Bank')]);
  });

  test('no answer or an answer of the wrong shape is a failure', () async {
    for (final reply in [null, 'com.example.kotak', 7]) {
      android.reply = reply;
      await discovery.refresh();
      expect(discovery.state, UpiDiscoveryState.unavailable, reason: '$reply');
    }
  });

  test('bad rows are skipped and a missing name falls back to the package', () async {
    android.reply = [
      null,
      'com.example.text',
      {'label': 'No package'},
      {'package': 'not a package', 'label': 'Bad'},
      {'package': 'com.example.unnamed', 'label': null},
      {'package': 'com.example.blank', 'label': ' \n '},
      kotak,
    ];
    await discovery.refresh();
    expect(found(), [
      ('com.example.unnamed', 'com.example.unnamed'),
      ('com.example.blank', 'com.example.blank'),
      ('com.example.kotak', 'Kotak Bank'),
    ]);
  });

  test('a refresh sees apps that were installed or removed since', () async {
    android.reply = [kotak];
    await discovery.refresh();
    android.reply = [hdfc];
    await discovery.refresh();
    expect(found(), [('com.example.hdfc', 'HDFC Bank')]);
  });

  test('a slow old answer cannot replace a newer one', () async {
    final slow = Completer<void>();
    android
      ..reply = [kotak]
      ..gate = slow;
    final first = discovery.refresh();
    await Future<void>.delayed(Duration.zero);
    android
      ..reply = [hdfc]
      ..gate = null;
    await discovery.refresh();
    slow.complete();
    await first;
    expect(found(), [('com.example.hdfc', 'HDFC Bank')]);
  });

  test('an answer after it is disposed is ignored', () async {
    final slow = Completer<void>();
    android
      ..reply = [kotak]
      ..gate = slow;
    final pending = discovery.refresh();
    await Future<void>.delayed(Duration.zero);
    discovery.dispose();
    slow.complete();
    await pending;
    expect(discovery.apps, isEmpty);
  });

  test('tells its listeners about each answer', () async {
    var changes = 0;
    discovery.addListener(() => changes++);
    await discovery.refresh();
    android.fails = true;
    await discovery.refresh();
    expect(changes, 2);
  });

  test('iPhone is told that apps can’t be listed and is never asked', () async {
    final iPhone = UpiDiscovery(supported: false);
    await iPhone.refresh();
    expect(iPhone.state, UpiDiscoveryState.unsupported);
    expect(iPhone.apps, isEmpty);
    expect(android.calls, isEmpty);
  });
}
