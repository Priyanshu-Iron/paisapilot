import 'package:material_ui/material_ui.dart';

import '../domain/entry.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// The name of a way of paying, from [Entry.paidVia]. Apps keep their own names, and "Cash" or
/// "Card" follow the language.
String paidViaIn(Strings s, String name) => name == PaymentPlatform.unknown.label
    ? s.notKnown
    : switch (PaymentPlatform.values.where((p) => p.label == name).firstOrNull) {
        final platform? => s.platform(platform),
        null => name,
      };

/// [names] as choices, known apps first and "Not known" last.
List<(String, String)> paidViaOptions(Strings s, Set<String> names) {
  int place(String name) => switch (PaymentPlatform.values.indexWhere((p) => p.label == name)) {
    -1 => PaymentPlatform.otherUpi.index,
    final index => index,
  };
  return [
    for (final name
        in names.toList()..sort((a, b) {
          final by = place(a).compareTo(place(b));
          return by == 0 ? a.compareTo(b) : by;
        }))
      (name, paidViaIn(s, name)),
  ];
}

/// A filter with its choices in a list. It shows [name] until something is chosen.
class PickChip<T extends Object> extends StatelessWidget {
  const PickChip({
    required this.strings,
    required this.name,
    required this.options,
    required this.value,
    required this.onChanged,
    this.shown,
    super.key,
  });

  final Strings strings;
  final String name;
  final List<(T, String)> options;

  /// Null for all of them.
  final T? value;

  /// What [value] is called, if it isn't in [options].
  final String? shown;
  final ValueChanged<T?> onChanged;

  Future<void> _open(BuildContext context) async {
    final at = options.indexWhere((option) => option.$1 == value || option.$2 == shown);
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Quiet.canvas,
      builder: (context) => Speech(
        strings,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(8, 20, 8, 12),
              child: RadioGroup<int>(
                // Dates can be ones that aren't in the list. Then nothing in it is chosen.
                groupValue: value == null
                    ? -1
                    : at < 0
                    ? null
                    : at,
                onChanged: (index) => Navigator.of(context).pop(index),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Semantics(
                        header: true,
                        child: Text(name, style: Theme.of(context).textTheme.titleMedium),
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final (index, label) in [
                      (-1, strings.all),
                      for (final (i, option) in options.indexed) (i, option.$2),
                    ])
                      RadioListTile<int>(value: index, title: Text(label), toggleable: true),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (picked != null) onChanged(picked < 0 ? null : options[picked].$1);
  }

  @override
  Widget build(BuildContext context) {
    final label =
        shown ?? options.where((option) => option.$1 == value).firstOrNull?.$2 ?? strings.all;
    return FilterChip(
      selected: value != null,
      showCheckmark: false,
      onSelected: (_) => _open(context),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              value == null ? name : label,
              semanticsLabel: '$name: $label',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Icon(Icons.arrow_drop_down, size: 20, color: value == null ? Quiet.muted : Colors.white),
        ],
      ),
    );
  }
}
