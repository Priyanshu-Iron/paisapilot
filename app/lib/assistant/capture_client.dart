import 'dart:convert';
import 'dart:typed_data';

import '../capture/extract_reader.dart';
import '../domain/calendar.dart';
import '../domain/candidate.dart';
import '../domain/entry.dart';
import '../domain/media.dart';
import 'connection.dart';

sealed class CaptureOutcome<T> {
  const CaptureOutcome();
}

/// What Sarvam read. Nothing in the ledger has changed.
class CaptureAnswer<T> extends CaptureOutcome<T> {
  const CaptureAnswer(this.value);
  final T value;
}

class CaptureFailed<T> extends CaptureOutcome<T> {
  const CaptureFailed(this.problem);
  final AiProblem problem;
}

/// The connection ended while the answer was on its way.
class CaptureStale<T> extends CaptureOutcome<T> {
  const CaptureStale();
}

/// The complete request about [pairs], character for character: only what helps to tell whether
/// each is one payment. Payment addresses, references and accounts have no place in it.
String pairsBody(List<(Candidate, Object)> pairs) => jsonEncode({
  'pairs': [
    for (final (found, other) in pairs)
      {
        'a': _record(found),
        'b': switch (other) {
          final Candidate c => _record(c),
          _ => _entryRecord(other as Entry),
        },
      },
  ],
});

Map<String, Object?> _record(Candidate c) =>
    _fields(c.amountPaise!, c.direction, c.at, c.timeKnown, c.payee, c.source);

Map<String, Object?> _entryRecord(Entry e) =>
    _fields(e.amountPaise, directionOf(e), e.at, e.timeKnown, e.recordedMerchant, e.source);

Map<String, Object?> _fields(
  int paise,
  PaymentDirection direction,
  DateTime at,
  bool timeKnown,
  String payee,
  EntrySource source,
) => {
  'amount_inr': paise % 100 == 0
      ? '${paise ~/ 100}'
      : '${paise ~/ 100}.${'${paise % 100}'.padLeft(2, '0')}',
  'direction': switch (direction) {
    PaymentDirection.outgoing => 'debit',
    PaymentDirection.incoming => 'credit',
    PaymentDirection.unknown => null,
  },
  'date': '${IstDay.of(at)}',
  'time': timeKnown ? istTime(at) : null,
  // Four digits in a row could be part of an account or phone number.
  'payee': payee == unknownPayee || payee.contains(RegExp(r'\d{4}|@')) ? null : payee,
  // The gateway knows neither of these two, and both are things the person put in.
  'source': source.isMessage ? 'manual' : source.name,
};

/// What Dictate made of a recording. [output] is null if it couldn't be turned into a list, and
/// [degraded] says why [text] is only the raw words. [language] is what it heard, such as `hi-IN`.
typedef Dictated = ({String text, String? output, String? degraded, String? language});

/// Sends files the person has just approved, by whichever route they chose.
class CaptureClient {
  CaptureClient(this._route, {this.timeout = const Duration(minutes: 4)});

  final Connection _route;

  /// A sleeping gateway takes a minute to wake, and Sarvam up to three to read ten pages.
  final Duration timeout;

  // The same as `limits` in `shared/capture.json`.
  static const maxPages = 10;
  static const maxFileBytes = 5 * 1024 * 1024;
  static const maxTotalBytes = 20 * 1024 * 1024;
  static const maxAudioBytes = 1024 * 1024;
  static const maxAudio = Duration(seconds: 30);

  /// What stops [files] from being sent, or null.
  static AiProblem? problemWith(List<MediaFile> files) {
    if (files.length > maxPages) return AiProblem.tooManyPages;
    final total = files.fold(0, (sum, file) => sum + file.bytes.length);
    return total > maxTotalBytes || files.any((f) => f.bytes.length > maxFileBytes)
        ? AiProblem.tooLarge
        : null;
  }

  /// These three check the gateway's answers, and return null for any other shape.
  static CaptureOutcome<Extracted>? readExtracted(ExtractKind kind, Object? answer) =>
      switch (answer) {
        {
          'result': final Map<String, Object?> result,
          'annotations': final Map<String, Object?> annotations,
          'pages': final int pages,
        } =>
          CaptureAnswer(
            Extracted(kind: kind, result: result, annotations: annotations, pages: pages),
          ),
        _ => null,
      };

  static CaptureOutcome<Dictated>? readDictated(Object? answer) => switch (answer) {
    {
      'text': final String text,
      'output': final String? output,
      'degraded': final String? degraded,
    } =>
      CaptureAnswer((
        text: text,
        output: output,
        degraded: degraded,
        language: switch (answer) {
          {'language_code': final String language} => language,
          _ => null,
        },
      )),
    _ => null,
  };

  static CaptureOutcome<Uint8List>? readSpeech(Object? answer) => switch (answer) {
    {'format': 'mp3', 'audio': final String audio} when audio.isNotEmpty => CaptureAnswer(
      base64Decode(audio),
    ),
    _ => null,
  };

  /// Sarvam merges the files of a [ExtractKind.receipt] into one payment, so send one at a time.
  Future<CaptureOutcome<Extracted>> extract(ExtractKind kind, List<MediaFile> files) async {
    if (problemWith(files) case final problem?) return CaptureFailed(problem);
    final started = _route.session;
    final outcome = await _route.postForm<CaptureOutcome<Extracted>>(
      '/v1/extract',
      fields: {'kind': kind.name},
      files: files,
      timeout: timeout,
      read: (answer) => readExtracted(kind, answer),
      failed: CaptureFailed.new,
    );
    return identical(started, _route.session) ? outcome : const CaptureStale();
  }

  /// Sends one recording of up to [maxAudio].
  Future<CaptureOutcome<Dictated>> dictate(MediaFile recording) async {
    if (recording.bytes.length > maxAudioBytes) return const CaptureFailed(AiProblem.tooLarge);
    final started = _route.session;
    final outcome = await _route.postForm<CaptureOutcome<Dictated>>(
      '/v1/dictate',
      fields: const {},
      files: [recording],
      timeout: const Duration(seconds: 120),
      read: readDictated,
      failed: CaptureFailed.new,
    );
    return identical(started, _route.session) ? outcome : const CaptureStale();
  }

  /// An MP3 of [text] read aloud.
  Future<CaptureOutcome<Uint8List>> readAloud(String text, String language) async {
    final started = _route.session;
    final outcome = await _route.post<CaptureOutcome<Uint8List>>(
      '/v1/tts',
      jsonEncode({'text': text, 'language_code': language}),
      timeout: const Duration(seconds: 90),
      read: readSpeech,
      failed: CaptureFailed.new,
    );
    return identical(started, _route.session) ? outcome : const CaptureStale();
  }

  /// How likely it is that each of the [count] pairs in [body] is one payment, from 0 to 1.
  Future<CaptureOutcome<List<double>>> decide(String body, int count) async {
    final started = _route.session;
    final outcome = await _route.post<CaptureOutcome<List<double>>>(
      '/v1/decide',
      body,
      timeout: const Duration(seconds: 90),
      read: (answer) => switch (answer) {
        {'same': final List<Object?> same}
            when same.length == count && same.every((s) => s is num && s >= 0 && s <= 1) =>
          CaptureAnswer([for (final sure in same) (sure! as num).toDouble()]),
        _ => null,
      },
      failed: CaptureFailed.new,
    );
    return identical(started, _route.session) ? outcome : const CaptureStale();
  }
}
