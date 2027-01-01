import 'entry.dart';
import 'merchant.dart';

/// Local classification and the independent, fixed catalog shown to the user.
final class PurposeHints {
  PurposeHints._(this.catalog, this._rules, this._durable, this.maxHints);

  factory PurposeHints.fromJson(Map<String, dynamic> json) {
    Set<String> words(Object? list) => (list! as List<dynamic>).cast<String>().toSet();
    final catalog = words(json['sendable']).difference(words(json['local_only']));
    return PurposeHints._(
      Set.unmodifiable(catalog),
      {
        for (final rule in (json['local_rules'] as Map<String, dynamic>).entries)
          for (final word in words(rule.value)) word: Category.values.byName(rule.key),
      },
      words(json['durable']),
      json['max_hints'] as int,
    );
  }

  final Set<String> catalog;
  final Map<String, Category> _rules;
  final Set<String> _durable;
  final int maxHints;

  bool accepts(List<String> selected) =>
      selected.isNotEmpty &&
      selected.length <= maxHints &&
      selected.toSet().length == selected.length &&
      selected.every(catalog.contains);

  /// The category every recognised word agrees on, or null.
  Category? localCategory(String merchant) {
    final found = {?merchantCategory(merchant), for (final word in _words(merchant)) ?_rules[word]};
    return found.length == 1 ? found.single : null;
  }

  /// Whether a shop's name suggests things bought once in a long while, such as appliances.
  bool looksDurable(String merchant) => _words(merchant).any(_durable.contains);

  static Set<String> _words(String merchant) => merchant
      .toLowerCase()
      .replaceAll('é', 'e')
      .split(RegExp('[^a-z0-9@]+'))
      .where((w) => w.isNotEmpty)
      .toSet();
}
