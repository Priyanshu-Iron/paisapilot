import 'entry.dart';

/// Reads generic purpose words, such as "metro" or "print", out of a merchant name.
///
/// Everything works from a fixed word list. A name, number or payment address is not on the
/// list, so there is no way for [sendable] to return one.
class PurposeHints {
  PurposeHints._(this._sendable, this._localOnly, this._rules, this.maxHints);

  factory PurposeHints.fromJson(Map<String, dynamic> json) {
    Set<String> words(Object? list) => (list! as List<dynamic>).cast<String>().toSet();
    return PurposeHints._(words(json['sendable']), words(json['local_only']), {
      for (final rule in (json['local_rules'] as Map<String, dynamic>).entries)
        for (final word in words(rule.value)) word: Category.values.byName(rule.key),
    }, json['max_hints'] as int);
  }

  final Set<String> _sendable;
  final Set<String> _localOnly;
  final Map<String, Category> _rules;
  final int maxHints;

  /// The category every recognised word agrees on, or null.
  Category? localCategory(String merchant) {
    final found = {for (final word in _words(merchant)) ?_rules[word]};
    return found.length == 1 ? found.single : null;
  }

  /// Words that may be offered for sending. Sorted, so the original name order is lost.
  List<String> sendable(String merchant) {
    final words = _words(merchant);
    if (words.any(_localOnly.contains)) return const [];
    return (words.where(_sendable.contains).toList()..sort()).take(maxHints).toList();
  }

  static Set<String> _words(String merchant) => merchant
      .toLowerCase()
      .replaceAll('é', 'e')
      .split(RegExp('[^a-z0-9@]+'))
      .where((w) => w.isNotEmpty)
      .toSet();
}
