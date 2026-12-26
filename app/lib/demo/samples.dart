import 'dart:convert';

import 'package:flutter/services.dart';

import '../assistant/capture_client.dart';
import '../capture/extract_reader.dart';
import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/media.dart';

/// Something made up to try. The gateway has a copy, and knows it by its [code].
sealed class Sample {
  const Sample(this.code, this.title);
  final String code;
  final String title;
}

/// Made-up screenshots, with an answer prepared by hand for when Sarvam isn't asked.
class SampleImage extends Sample {
  const SampleImage._(super.code, super.title, this.detail, this.kind, this.files, this.saved);
  final String detail;
  final ExtractKind kind;
  final List<MediaFile> files;
  final Extracted saved;
}

/// A bundled recording in a computer voice, with an answer prepared by hand.
class SampleRecording extends Sample {
  const SampleRecording._(super.code, super.title, this.seconds, this.mp3, this.saved);
  final int seconds;
  final Uint8List mp3;
  final Dictated saved;
}

/// Everything on the "Missed payments" web page that isn't live. `tool/make_samples.py` makes it.
class Samples {
  const Samples._(this.images, this.recordings, this._ledger);

  static Future<Samples> load(AssetBundle bundle) async {
    Future<Uint8List> read(String path) async => Uint8List.sublistView(await bundle.load(path));
    final all =
        jsonDecode(await bundle.loadString('assets/samples/samples.json')) as Map<String, dynamic>;
    List<Map<String, dynamic>> list(String name) =>
        (all[name] as List<dynamic>).cast<Map<String, dynamic>>();
    return Samples._(
      [
        for (final image in list('images'))
          SampleImage._(
            image['code'] as String,
            image['title'] as String,
            image['detail'] as String,
            ExtractKind.values.byName(image['kind'] as String),
            [
              for (final file in image['files'] as List<dynamic>)
                MediaFile.tryRead(await read('assets/samples/$file'))!,
            ],
            _extracted(image),
          ),
      ],
      [
        for (final recording in list('recordings'))
          SampleRecording._(
            recording['code'] as String,
            recording['title'] as String,
            recording['seconds'] as int,
            await read('assets/voice/${recording['file']}'),
            _dictated(recording['prepared'] as Map<String, dynamic>),
          ),
      ],
      list('ledger'),
    );
  }

  final List<SampleImage> images;
  final List<SampleRecording> recordings;
  final List<Map<String, dynamic>> _ledger;

  static Extracted _extracted(Map<String, dynamic> image) {
    final prepared = image['prepared'] as Map<String, dynamic>;
    return Extracted(
      kind: ExtractKind.values.byName(image['kind'] as String),
      result: prepared['result'] as Map<String, dynamic>,
      annotations: prepared['annotations'] as Map<String, dynamic>,
      pages: prepared['pages'] as int,
    );
  }

  static Dictated _dictated(Map<String, dynamic> prepared) => (
    text: prepared['text'] as String,
    output: prepared['output'] as String,
    degraded: null,
    language: prepared['language_code'] as String,
  );

  /// Payments that alerts have already caught by [now], which is an [eveningOf] some day.
  List<Entry> ledger(DateTime now) => [
    for (final (i, row) in _ledger.indexed)
      Entry(
        id: 'sample-$i',
        source: EntrySource.values.byName(row['source'] as String),
        paymentPlatform: PaymentPlatform.values.byName(row['app'] as String),
        at: _at(now, row['days_ago'] as int, row['time'] as String),
        merchant: row['merchant'] as String,
        amountPaise: (row['rupees'] as int) * 100,
        kind: EntryKind.expense,
        status: EntryStatus.settled,
        direction: PaymentDirection.outgoing,
        userCategory: Category.values.byName(row['category'] as String),
      ),
  ];

  static DateTime _at(DateTime now, int daysAgo, String time) {
    final [hours, minutes] = time.split(':').map(int.parse).toList();
    return IstDay.of(now).addDays(-daysAgo).start.add(Duration(hours: hours, minutes: minutes));
  }
}

/// 9 pm on the day of [now], or [now] if it is later. The samples say "Today", so the page can't
/// open before they happened.
DateTime eveningOf(DateTime now) {
  final evening = IstDay.of(now).start.add(const Duration(hours: 21));
  return now.isAfter(evening) ? now : evening;
}
