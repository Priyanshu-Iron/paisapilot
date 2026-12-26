import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart';

import '../assistant/connection.dart' show AiProblem;
import '../domain/calendar.dart';
import '../domain/media.dart';
import 'extract_reader.dart';
import 'waiting_files.dart';

/// A file as it arrived. [name] is only used to find its day, and is then forgotten.
typedef RawFile = ({Uint8List? bytes, String? name, DateTime? modifiedAt, bool tooBig});

/// Puts files that were shared or picked in the queue. Nothing here reads or sends them.
///
/// `ShareChannel` in Kotlin is the other end. It exists only on Android.
class SharedIntake extends ChangeNotifier {
  SharedIntake(this.waiting, {required this._clock, this._picker}) {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'arrived') await _take();
    });
  }

  static const channel = MethodChannel('paisapilot/shared');

  final WaitingFiles waiting;
  final DateTime Function() _clock;
  final Future<List<RawFile>> Function()? _picker;

  bool get canPick => _picker != null;

  /// Goes up each time files arrive that the person should be shown.
  int get offered => _offered;
  var _offered = 0;

  /// Why some of the last files were left out, or null.
  AiProblem? get problem => _problem;
  AiProblem? _problem;

  var _started = false;

  /// Collects whatever opened the app. Call it once the ledger is open.
  Future<void> start() async {
    _started = true;
    await _take();
  }

  Future<void> _take() async {
    if (!_started) return;
    final List<Object?>? rows;
    try {
      rows = await channel.invokeListMethod<Object?>('take');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
    if (rows == null || rows.isEmpty) return;
    await add([
      for (final row in rows)
        if (row is Map<Object?, Object?>)
          (
            bytes: row['bytes'] as Uint8List?,
            name: row['name'] as String?,
            modifiedAt: switch (row['modified']) {
              final int at => DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
              _ => null,
            },
            tooBig: row['tooBig'] == true,
          ),
    ]);
  }

  /// Opens the phone's own picker. The app never sees the rest of the gallery.
  Future<void> pick() async {
    final picked = await _picker?.call() ?? const [];
    if (picked.isNotEmpty) await add(picked);
  }

  Future<void> add(List<RawFile> files) async {
    _problem = null;
    final good = <({MediaFile file, DateTime? takenAt})>[];
    for (final (index, raw) in files.indexed) {
      final file = raw.bytes == null ? null : MediaFile.tryRead(raw.bytes!);
      if (file == null) {
        _problem ??= raw.tooBig
            ? AiProblem.tooLarge
            : index >= 10
            ? AiProblem.tooManyPages
            : AiProblem.unsupportedFile;
      } else {
        good.add((file: file, takenAt: _dayOf(raw)));
      }
    }
    if (await waiting.add(good) > 0) _problem ??= AiProblem.tooManyPages;
    _offered++;
    notifyListeners();
  }

  /// Null if nothing says. Android gives a shared copy today's date, so a day in the name comes
  /// first, and a file date of today proves nothing.
  DateTime? _dayOf(RawFile raw) {
    final today = IstDay.of(_clock());
    final named = dayInName(raw.name ?? '');
    if (named != null && IstDay.of(named).compareTo(today) <= 0) return named;
    final modified = raw.modifiedAt;
    return modified != null && IstDay.of(modified).compareTo(today) < 0 ? modified : null;
  }

  @override
  void dispose() {
    channel.setMethodCallHandler(null);
    super.dispose();
  }
}
