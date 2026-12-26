import 'package:flutter/foundation.dart';

import '../domain/calendar.dart';
import 'one_tap.dart';

/// A clock time in India.
typedef DayTime = ({int hour, int minute});

/// The next moment after [now] when it is [at] in India.
DateTime nextReminder(DateTime now, DayTime at) {
  final time = Duration(hours: at.hour, minutes: at.minute);
  final today = IstDay.of(now);
  final next = today.start.add(time);
  return next.isAfter(now) ? next : today.addDays(1).start.add(time);
}

/// Asks once a day whether a payment is missing. Off until the person turns it on.
abstract class EveningReminder extends ChangeNotifier with OneTap {
  static const usual = (hour: 21, minute: 0);

  /// Null while it is off.
  DayTime? get at => _at;
  DayTime? _at;

  @protected
  set at(DayTime? time) {
    _at = time;
    notifyListeners();
  }

  /// Finds out whether it is on. Asks for nothing.
  Future<void> start();

  /// Also changes the time. False if notifications aren't allowed.
  Future<bool> turnOn(DayTime time);
  Future<void> turnOff();
}
