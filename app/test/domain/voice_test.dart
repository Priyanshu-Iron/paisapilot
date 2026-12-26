import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/entry.dart';
import 'package:paisapilot/domain/voice.dart';

import '../shared.dart';

void main() {
  test('a clear sentence becomes a draft', () {
    for (final example in maps(voiceContract['drafts'])) {
      final heard = example['heard'] as String;
      final draft = voice.draftFrom(heard, hints);
      expect(draft?.merchant, example['merchant'], reason: heard);
      expect(draft?.amountPaise, example['amount_paise'], reason: heard);
      expect(draft?.category?.name, example['category'], reason: heard);
    }
  });

  test('anything unclear, unknown or not spent is refused', () {
    for (final example in maps(voiceContract['not_drafts'])) {
      expect(
        voice.draftFrom(example['heard'] as String, hints),
        isNull,
        reason: example['name'] as String,
      );
    }
  });

  test('malformed transcripts are refused', () {
    for (final example in maps(voiceContract['invalid_transcripts'])) {
      if (example['text'] case final String text) {
        expect(voice.isTranscript(text), isFalse, reason: example['name'] as String);
        expect(voice.draftFrom(text, hints), isNull, reason: example['name'] as String);
      }
    }
  });

  test('each written version gives what its recording says', () {
    ExpenseDraft? draft(String code) =>
        voice.draftFrom(voice.samples.firstWhere((s) => s.code == code).written, hints);
    final cafe = draft('cafe_english')!;
    expect((cafe.merchant, cafe.amountPaise, cafe.category), ('Neem Café', 24000, Category.food));
    final metro = draft('metro_hindi')!;
    expect((metro.merchant, metro.amountPaise), ('Gulmohar Metro', 6000));
    expect(draft('not_an_expense'), isNull);
  });

  test('a request body is one listed code and nothing else', () {
    expect(voice.samples.map((s) => s.body), [
      '{"sample":"cafe_english"}',
      '{"sample":"metro_hindi"}',
      '{"sample":"not_an_expense"}',
    ]);
    expect(voice.passages.map((p) => p.body), [
      '{"passage":"estimate_english"}',
      '{"passage":"estimate_hindi"}',
    ]);
  });
}
