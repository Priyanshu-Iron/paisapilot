import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/calendar.dart';
import 'evening_reminder.dart';

/// Has the phone ask for permission to show notifications, if it still has to.
Future<bool> allowNotifications() async {
  final plugin = FlutterLocalNotificationsPlugin();
  final android = plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  if (android != null) return await android.requestNotificationsPermission() ?? false;
  final ios = plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
  return await ios?.requestPermissions(alert: true, sound: true) ?? false;
}

/// A daily notification on the phone. The phone remembers it, so the ledger doesn't have to.
class DeviceReminder extends EveningReminder {
  DeviceReminder({required this._clock});

  final DateTime Function() _clock;
  final _plugin = FlutterLocalNotificationsPlugin();

  static const _id = 1;

  /// India has had one offset since 1945, so there is no need for a time zone database.
  static final _india = tz.Location('Asia/Kolkata', [tz.minTime], [0], [
    const tz.TimeZone(Duration(hours: 5, minutes: 30), isDst: false, abbreviation: 'IST'),
  ]);
  static final _payload = RegExp(r'^recap (\d\d):(\d\d)$');

  var _started = false;

  @override
  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_reminder'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: _opened,
      );
      for (final request in await _plugin.pendingNotificationRequests()) {
        if (_payload.firstMatch(request.payload ?? '') case final match?) {
          at = (hour: int.parse(match[1]!), minute: int.parse(match[2]!));
        }
      }
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch != null && launch.didNotificationLaunchApp) _opened(launch.notificationResponse);
    } on Object {
      // The app works without it, and Settings shows it as off.
    }
  }

  void _opened(NotificationResponse? response) {
    if (_payload.hasMatch(response?.payload ?? '')) tapped();
  }

  @override
  Future<bool> turnOn(DayTime time) async {
    try {
      if (!await allowNotifications()) return false;
      final next = tz.TZDateTime.from(nextReminder(_clock(), time), _india);
      await _plugin.zonedSchedule(
        id: _id,
        title: 'Aaj kuch chhoota? Bolo.',
        body: 'Tap to say or type what you spent.',
        scheduledDate: next,
        payload: 'recap ${istTime(next)}',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('recap', 'Evening reminder'),
          iOS: DarwinNotificationDetails(),
        ),
        // An exact time would need one more permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } on Object {
      return false;
    }
    at = time;
    return true;
  }

  @override
  Future<void> turnOff() async {
    await _plugin.cancel(id: _id);
    at = null;
  }
}
