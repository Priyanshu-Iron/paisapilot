import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/domain/entry.dart';

import '../shared.dart';

void main() {
  test('bundled copies match the shared files', () {
    for (final (copy, original) in [
      ('purpose_hints.json', 'purpose_hints.json'),
      ('strategies.json', 'strategies.json'),
      ('canonical_week.json', 'golden/canonical_week.json'),
      ('followup_fortnight.json', 'golden/followup_fortnight.json'),
      ('save_month.json', 'golden/save_month.json'),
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

  test(
    'fuel counts as travel, but only as a whole word, and its name is never offered to send',
    () {
      for (final name in ['FERN PETROLEUM', 'Fern Petroleums', 'Fern Petrol Pump', 'Fern Fuels']) {
        expect(hints.localCategory(name), Category.travel, reason: name);
      }
      expect(hints.localCategory('Petroleumwala'), isNull);
      expect(hints.localCategory('Petroleum Cafe'), isNull, reason: 'the words disagree');
      expect(hints.catalog, isNot(contains('petroleum')));
    },
  );

  test('food places are known by what they sell, however it is spelled', () {
    for (final name in [
      'Sharma Juice Corner',
      'CHAAP MAHA',
      'Briyani House',
      'Biriyani Point',
      'Biryani House',
      'Fern Momos',
      'Neem Dosa Center',
      'Fern Pizza',
      'Neem Burger Point',
      'Fern Bhojnalaya',
      'Fern Lassi',
      'Neem Mithai',
      'Neem Paratha',
      'Swiggy',
      'ZOMATO LTD',
    ]) {
      expect(hints.localCategory(name), Category.food, reason: name);
    }
    expect(hints.localCategory('Swiggy Instamart'), isNull, reason: 'a meal or groceries');
    expect(hints.localCategory('Chaapa Reed'), isNull, reason: 'only whole words');
  });

  test('well-known apps have a category, but their names are never offered to send', () {
    for (final (name, category) in [
      ('UBER INDIA', Category.travel),
      ('Rapido', Category.travel),
      ('Fern Cabs', Category.travel),
      ('IRCTC', Category.travel),
      ('Blinkit', Category.groceries),
      ('Zepto', Category.groceries),
      ('BIGBASKET', Category.groceries),
      ('Flipkart', Category.shopping),
      ('Myntra', Category.shopping),
      ('Netflix', Category.entertainment),
    ]) {
      expect(hints.localCategory(name), category, reason: name);
    }
    for (final word in ['swiggy', 'uber', 'blinkit', 'netflix', 'chaap']) {
      expect(hints.catalog, isNot(contains(word)));
    }
  });

  test('local rules give no answer when words are unknown or disagree', () {
    expect(hints.localCategory('Sri Print Point'), isNull);
    expect(hints.localCategory('Asha'), isNull);
    expect(hints.localCategory('Petrol Pump Cafe'), isNull);
  });

  test('the picker uses the fixed catalog without local-only words or free text', () {
    final source = readShared('purpose_hints.json');
    expect(hints.catalog, orderedEquals(source['sendable']! as List<dynamic>));
    expect(
      hints.catalog.intersection((source['local_only']! as List<dynamic>).cast<String>().toSet()),
      isEmpty,
    );
    expect(() => hints.catalog.add('extra'), throwsUnsupportedError);
    expect(hints.maxHints, 5);
    expect(hints.accepts(['print', 'repair', 'auto', 'cafe', 'book']), isTrue);
    expect(hints.accepts(['repair', 'repair']), isFalse);
    expect(hints.accepts(['print shop']), isFalse);
  });
}
