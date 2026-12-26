import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/extract_reader.dart';
import 'package:paisapilot/capture/recap_reader.dart';
import 'package:paisapilot/demo/samples.dart';
import 'package:paisapilot/domain/calendar.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/ledger.dart';
import 'package:paisapilot/domain/matching.dart';

/// The made-up screenshots and recordings that go with the web pages.
import '../shared.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.parse('2026-12-26T21:00:00+05:30');
  late Samples samples;
  setUpAll(() async => samples = await Samples.load(rootBundle));

  List<(int?, Match)> read(int index) {
    final sample = samples.images[index];
    final found = Reading(
      sample.saved,
      takenAt: [for (final _ in sample.files) now],
      batch: 'b',
    ).candidates;
    return [
      for (final (c, match) in matchCandidates(
        found,
        Ledger.resolve(samples.ledger(now), rules: const {}, hints: hints),
      ))
        (c.amountPaise, match),
    ];
  }

  test('every image is there and says that it is a sample', () {
    expect(samples.images, hasLength(3));
    expect(samples.images.expand((s) => s.files), hasLength(4));
    final written = File('../tool/make_samples.py').readAsStringSync();
    expect(written, contains('SAMPLE, NOT REAL'));
  });

  test('the receipt is a payment that the ledger doesn’t have', () {
    final (paise, match) = read(0).single;
    expect(paise, 11200);
    expect(match, isA<NewPayment>());
  });

  test('the payment list has known, repeated, failed and unclear payments, and new ones', () {
    final found = read(1);
    expect(
      [for (final (paise, _) in found) paise],
      [14000, 2000, 25000, 30800, 30800, 8500, 50000],
    );
    expect(found[0].$2, isA<NewPayment>());
    expect(found[1].$2, isA<SamePayment>());
    expect(found[2].$2, isA<Excluded>());
    expect(found[3].$2, isA<NewPayment>());
    expect(found[4].$2, isA<Repeat>().having((r) => r.sure, 'sure', isTrue));
    expect(found[5].$2, isA<MaybeSame>());
  });

  test('the smudged amount has to be checked', () {
    final reading = Reading(samples.images[2].saved, takenAt: [now], batch: 'b');
    expect(reading.candidates.single.shaky, isTrue);
  });

  test('each recording has one expense in it', () {
    final heard = [
      for (final recording in samples.recordings)
        readRecap(recording.saved.output, now: now, batch: 'b').candidates.single.amountPaise,
    ];
    expect(heard, [6000, 24000]);
  });

  test('the ledger only has the past in it, at any time of day', () {
    for (final hour in [0, 9, 20, 23]) {
      final at = eveningOf(IstDay.of(now).start.add(Duration(hours: hour, minutes: 30)));
      expect(IstDay.of(at), IstDay.of(now));
      expect(at.isBefore(IstDay.of(now).start.add(const Duration(hours: 21))), isFalse);
      expect(samples.ledger(at).every((e) => e.at.isBefore(at)), isTrue);
    }
    expect(samples.ledger(now).map((e) => e.source).toSet(), {EntrySource.alert});
  });

  test('the prepared answers have the fields that Sarvam is asked for', () {
    final asked =
        (jsonDecode(File('../shared/capture.json').readAsStringSync()) as Map)['extract'] as Map;
    for (final sample in samples.images) {
      final fields = ((asked[sample.kind.name] as Map)['schema'] as Map)['properties'] as Map;
      expect(fields.keys, containsAll(sample.saved.result.keys));
    }
  });
}
