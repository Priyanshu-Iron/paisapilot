import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart';

import '../assistant/connection.dart' show AiProblem;
import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/media.dart';
import 'extract_reader.dart';
import 'message_reader.dart';
import 'table_reader.dart';
import 'waiting_files.dart';

/// A file as it arrived. [name] is only used to find its day, and is then forgotten.
typedef RawFile = ({Uint8List? bytes, String? name, DateTime? modifiedAt, bool tooBig});

/// Payments from CSV and Excel files. [unread] and [older] are as in [TableRead].
typedef Statement = ({List<Candidate> payments, int files, int unread, int older});

/// Opens Android's own file list, which needs no permission. What is chosen there arrives like a
/// share, so nothing comes back from here.
Future<List<RawFile>> chooseOnAndroid() async {
  await SharedIntake.channel.invokeMethod<void>('choose');
  return const [];
}

/// Takes the password off a file without sending it anywhere. Null if the password is wrong. Throws
/// a [PlatformException] if the file can't be opened here at all.
typedef Unlocker = Future<Uint8List?> Function(Uint8List bytes, String password);

/// `Unlock.kt` does the work.
Future<Uint8List?> unlockOnAndroid(Uint8List bytes, String password) =>
    SharedIntake.channel.invokeMethod<Uint8List>('unlock', {'bytes': bytes, 'password': password});

/// Puts images and PDFs that were shared or picked in the queue, and reads CSV and Excel files,
/// which never join it. Nothing here sends anything.
///
/// `ShareChannel` in Kotlin is the other end. It exists only on Android.
class SharedIntake extends ChangeNotifier {
  SharedIntake(this.waiting, {required this._clock, this._picker, this._chooser, this._unlocker}) {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'arrived') await _take();
    });
  }

  static const channel = MethodChannel('paisapilot/shared');

  final WaitingFiles waiting;
  final DateTime Function() _clock;
  final Future<List<RawFile>> Function()? _picker;

  bool get canPick => _picker != null;

  /// Opens a list of files, for the statements that aren't in the gallery.
  final Future<List<RawFile>> Function()? _chooser;

  bool get canChoose => _chooser != null;

  /// What was read from CSV and Excel files and hasn't been looked over yet. It is only in memory.
  Statement? get statement => _statement;
  Statement? _statement;

  final Unlocker? _unlocker;

  /// How many statements wait for their password. They are only in memory.
  int get locked => _locked.length;
  List<RawFile> _locked = const [];

  /// Tries [password] on every locked file, since they are often from one bank. True if it opened
  /// one. The password is not kept.
  Future<bool> unlock(String password) async {
    final visit = _visit;
    final done = <Uint8List>{};
    final open = <RawFile>[];
    AiProblem? problem;
    for (final raw in _locked) {
      try {
        final bytes = await _unlocker!(raw.bytes!, password);
        if (bytes == null) continue;
        open.add((bytes: bytes, name: raw.name, modifiedAt: raw.modifiedAt, tooBig: false));
      } on PlatformException {
        problem = MediaFile.tryRead(raw.bytes!) == null ? AiProblem.oldExcel : AiProblem.lockedPdf;
      }
      done.add(raw.bytes!);
    }
    if (visit != _visit) return false;
    // More may have arrived in the meantime.
    _locked = [
      for (final raw in _locked)
        if (!done.contains(raw.bytes)) raw,
    ];
    if (open.isNotEmpty) await _add(open, visit: visit);
    if (problem != null) {
      _problem = problem;
      notifyListeners();
    }
    return open.isNotEmpty;
  }

  /// What was read from a message that was shared or pasted. Its `found` is null if there was no
  /// payment. The message itself is dropped at once, and what was read is only in memory.
  ({MessageRead? found})? get message => _messages.firstOrNull;
  final _messages = <({MessageRead? found})>[];

  /// How many wait behind [message]. Any app can share one at any time, so a new one never takes
  /// the place of the one that the person is looking at.
  int get moreMessages => _messages.isEmpty ? 0 : _messages.length - 1;

  /// The rest are dropped, and can be shared again.
  static const mostMessages = 5;

  void readText(String text) {
    if (_messages.length >= mostMessages) return;
    _messages.add((found: readMessage(text, now: _clock(), batch: waiting.newId())));
    notifyListeners();
  }

  /// Lets go of the one on show.
  void forgetMessage() {
    if (_messages.isEmpty) return;
    _messages.removeAt(0);
    notifyListeners();
  }

  void skipLocked() {
    _locked = const [];
    notifyListeners();
  }

  /// Goes up when the person leaves, so that a file that is still being opened isn't kept.
  var _visit = 0;

  /// Lets go of the files that are only in memory.
  void forgetFiles() {
    _visit++;
    _statement = null;
    _locked = const [];
  }

  /// Goes up when the ledger is erased, so that nothing from before turns up in the new one.
  var _life = 0;

  /// Lets go of everything that was shared, here and in Android, including what is on its way.
  /// [start] has to be called again before anything else is taken.
  Future<void> forget() async {
    _life++;
    _started = false;
    _messages.clear();
    _problem = null;
    forgetFiles();
    notifyListeners();
    try {
      await channel.invokeMethod<void>('discard');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  Future<bool> _hasPassword(Uint8List bytes) async {
    if (_unlocker == null) return false;
    if (isLockedExcel(bytes)) return true;
    if (MediaFile.tryRead(bytes)?.kind != MediaKind.pdf || !_holds(bytes, _encrypt)) return false;
    try {
      // Some only stop people from changing them, and open without a password.
      return await _unlocker(bytes, '') == null;
    } on PlatformException {
      return false;
    }
  }

  static final _encrypt = '/Encrypt'.codeUnits;

  static bool _holds(Uint8List bytes, List<int> marks) {
    for (var i = bytes.indexOf(marks[0]); i >= 0; i = bytes.indexOf(marks[0], i + 1)) {
      if (i + marks.length <= bytes.length && marks.indexed.every((m) => bytes[i + m.$1] == m.$2)) {
        return true;
      }
    }
    return false;
  }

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
    final life = _life;
    final List<Object?>? rows;
    try {
      final text = await channel.invokeMethod<String>('takeMessage');
      if (life != _life) return;
      if (text != null) {
        _offered++;
        readText(text);
      }
      rows = await channel.invokeListMethod<Object?>('take');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
    if (life != _life || rows == null || rows.isEmpty) return;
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
    final life = _life;
    final picked = await _picker?.call() ?? const [];
    if (life == _life && picked.isNotEmpty) await add(picked);
  }

  Future<void> choose() async {
    final life = _life;
    final chosen = await _chooser?.call() ?? const [];
    if (life == _life && chosen.isNotEmpty) await add(chosen);
  }

  Future<void> add(List<RawFile> files) => _add(files);

  /// With [visit], only while that one lasts.
  Future<void> _add(List<RawFile> files, {int? visit}) async {
    final life = _life;
    bool left() => life != _life || visit != null && visit != _visit;
    _problem = null;
    final batch = waiting.newId();
    final good = <({MediaFile file, DateTime? takenAt})>[];
    for (final (index, raw) in files.indexed) {
      final hasPassword = raw.bytes != null && await _hasPassword(raw.bytes!);
      if (left()) return;
      if (hasPassword) {
        _locked = [..._locked, raw];
        continue;
      }
      final file = raw.bytes == null ? null : MediaFile.tryRead(raw.bytes!);
      if (file != null) {
        good.add((file: file, takenAt: _dayOf(raw)));
      } else if (raw.bytes case final bytes?) {
        final outcome = await readTable(bytes, now: _clock(), batch: batch);
        if (left()) return;
        switch (outcome) {
          case final TableRead table:
            _keep(table);
          case OldExcel():
            _problem ??= AiProblem.oldExcel;
          case NoTable():
            _problem ??= _tableName.hasMatch(raw.name ?? '')
                ? AiProblem.noTable
                : AiProblem.unsupportedFile;
        }
      } else {
        _problem ??= raw.tooBig
            ? AiProblem.tooLarge
            : index >= 10
            ? AiProblem.tooManyPages
            : AiProblem.unsupportedFile;
      }
    }
    if (left()) return;
    if (await waiting.add(good) > 0) _problem ??= AiProblem.tooManyPages;
    _offered++;
    notifyListeners();
  }

  static final _tableName = RegExp(r'\.(csv|tsv|txt|xlsx?|xlsm)$', caseSensitive: false);

  /// After what is already there, so that changes the person has made to it still fit.
  void _keep(TableRead table) {
    final (:payments, :files, :unread, :older) =
        _statement ?? (payments: const <Candidate>[], files: 0, unread: 0, older: 0);
    _statement = (
      payments: [...payments, for (final payment in table.payments) payment.onPage(files)],
      files: files + 1,
      unread: unread + table.unread,
      older: older + table.older,
    );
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
