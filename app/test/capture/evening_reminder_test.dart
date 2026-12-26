import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/device_reminder.dart';
import 'package:paisapilot/capture/evening_reminder.dart';

/// Talks to the real plugin's Dart side. Only Android is pretend.
void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  late List<MethodCall> calls;
  late bool allowed;
  late List<Map<String, Object?>> pending;
  Map<String, Object?>? opened;
  var now = DateTime.parse('2026-12-26T20:00:00+05:30');

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls = [];
    allowed = true;
    pending = [];
    opened = null;
    now = DateTime.parse('2026-12-26T20:00:00+05:30');
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' => true,
        'requestNotificationsPermission' => allowed,
        'pendingNotificationRequests' => pending,
        'getNotificationAppLaunchDetails' => opened,
        _ => null,
      };
    });
  });

  DeviceReminder reminder() => DeviceReminder(clock: () => now);
  Map<Object?, Object?> scheduled() =>
      calls.singleWhere((c) => c.method == 'zonedSchedule').arguments as Map<Object?, Object?>;

  test('starting asks for nothing and shows nothing', () async {
    final r = reminder();
    await r.start();
    expect(r.at, isNull);
    expect(calls.map((c) => c.method), isNot(contains('requestNotificationsPermission')));
    expect(calls.map((c) => c.method), isNot(contains('zonedSchedule')));
  });

  test('turning it on asks once, then repeats every day at that time in India', () async {
    final r = reminder();
    await r.start();
    expect(await r.turnOn((hour: 21, minute: 0)), isTrue);
    expect(r.at, (hour: 21, minute: 0));
    final sent = scheduled();
    expect(sent['title'], 'Aaj kuch chhoota? Bolo.');
    expect(sent['timeZoneName'], 'Asia/Kolkata');
    expect(sent['scheduledDateTime'], startsWith('2026-12-26T21:00:00'));
    expect(sent['matchDateTimeComponents'], DateTimeComponents.time.index);
    final android = sent['platformSpecifics']! as Map<Object?, Object?>;
    // An exact alarm would need one more permission.
    expect(android['scheduleMode'], AndroidScheduleMode.inexactAllowWhileIdle.name);
  });

  test('a time that has passed today starts tomorrow', () async {
    now = DateTime.parse('2026-12-26T21:00:00+05:30');
    final r = reminder();
    await r.start();
    await r.turnOn((hour: 21, minute: 0));
    expect(scheduled()['scheduledDateTime'], startsWith('2026-12-27T21:00:00'));
  });

  test('without permission it stays off', () async {
    allowed = false;
    final r = reminder();
    await r.start();
    expect(await r.turnOn((hour: 21, minute: 0)), isFalse);
    expect(r.at, isNull);
    expect(calls.map((c) => c.method), isNot(contains('zonedSchedule')));
  });

  test('it is remembered by Android, so the next start knows the time', () async {
    pending = [
      {'id': 1, 'title': 't', 'body': 'b', 'payload': 'recap 20:30'},
    ];
    final r = reminder();
    await r.start();
    expect(r.at, (hour: 20, minute: 30));
    await r.turnOff();
    expect(r.at, isNull);
    expect(calls.last.method, 'cancel');
  });

  test('a tap that opened the app counts once', () async {
    opened = {
      'notificationLaunchedApp': true,
      'notificationResponse': {
        'notificationId': 1,
        'notificationResponseType': 0,
        'payload': 'recap 21:00',
      },
    };
    final r = reminder();
    await r.start();
    expect(r.takeTap(), isTrue);
    await r.start();
    expect(r.takeTap(), isFalse);
  });

  test('the next time is never now or in the past', () {
    final at = (hour: 21, minute: 0);
    DateTime next(String now) => nextReminder(DateTime.parse(now), at).toUtc();
    expect(next('2026-12-31T20:59:59+05:30'), DateTime.utc(2026, 12, 31, 15, 30));
    expect(next('2026-12-31T21:00:00+05:30'), DateTime.utc(2027, 1, 1, 15, 30));
    expect(next('2026-12-31T00:10:00+05:30'), DateTime.utc(2026, 12, 31, 15, 30));
  });
}
