import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/entry.dart';

import '../shared.dart';

void main() {
  test('bundled copies match the shared files', () {
    for (final (copy, original) in [
      ('purpose_hints.json', 'purpose_hints.json'),
      ('canonical_week.json', 'golden/canonical_week.json'),
    ]) {
      expect(
        File('assets/shared/$copy').readAsBytesSync(),
        File('${sharedDir.path}/$original').readAsBytesSync(),
        reason: 'run tool/sync_shared.sh',
      );
    }
  });

  test('categories match the shared contract', () {
    expect(Category.values.map((c) => c.name), classificationContract['categories']);
  });

  test('local rules read obvious words without AI', () {
    expect(hints.localCategory('Neem Café'), Category.food);
    expect(hints.localCategory('GULMOHAR METRO'), Category.travel);
    expect(hints.localCategory('City Clinic'), Category.health);
  });

  test('local rules give no answer when words are unknown or disagree', () {
    expect(hints.localCategory('Sri Print Point'), isNull);
    expect(hints.localCategory('Asha'), isNull);
    expect(hints.localCategory('Petrol Pump Cafe'), isNull);
  });

  test('only generic words can be offered for sending, in alphabetical order', () {
    expect(hints.sendable('Sri Print Point'), ['print']);
    expect(hints.sendable('Mehta Mobile Repair Shop 9876543210 mehta@bank'), [
      'mobile',
      'repair',
      'shop',
    ]);
  });

  test('names and private words are never offered', () {
    expect(hints.sendable('Asha Rao'), isEmpty);
    expect(
      hints.sendable('City Clinic Store'),
      isEmpty,
      reason: 'one private word keeps the whole entry on the phone',
    );
  });

  test('words hidden inside a longer word are not matched', () {
    expect(hints.sendable('Printwala Shopee'), isEmpty);
  });

  test('offers at most five words', () {
    expect(hints.sendable('auto bus cab metro petrol taxi'), hasLength(5));
  });
}
