import 'package:flutter/widgets.dart' show StringCharacters;

import 'money.dart';

/// Money the person says they put aside. PaisaPilot can't see or move it.
class SetAside {
  const SetAside({required this.at, required this.paise});

  static SetAside? tryParse(Object? json) {
    if (json case {'at': final String at, 'paise': final int paise}) {
      final time = DateTime.tryParse(at);
      if (time != null && paise > 0 && paise <= maxAmountPaise) {
        return SetAside(at: time, paise: paise);
      }
    }
    return null;
  }

  final DateTime at;
  final int paise;

  Map<String, dynamic> toJson() => {'at': at.toIso8601String(), 'paise': paise};
}

/// Something the person wants to save for, and what they say they have put aside for it.
///
/// Progress is only ever [aside]. It is never worked out from spending, a cap or an estimate.
class SavingsGoal {
  const SavingsGoal({required this.name, required this.targetPaise, this.aside = const []});

  static const maxNameLength = 40;

  /// Null if any part can't be read, so that no amount is dropped without the person knowing.
  static SavingsGoal? tryParse(Object? json) {
    if (json case {'name': final String name, 'target_paise': final int target}) {
      final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
      final aside = switch (json['aside']) {
        null => const <SetAside>[],
        final List<dynamic> all => all.map(SetAside.tryParse).toList(),
        _ => const [null],
      };
      if (clean.isNotEmpty &&
          clean.characters.length <= maxNameLength &&
          target > 0 &&
          target <= maxAmountPaise &&
          !aside.contains(null)) {
        final goal = SavingsGoal(
          name: clean,
          targetPaise: target,
          aside: List.unmodifiable(aside.nonNulls),
        );
        if (goal.asidePaise <= maxAmountPaise) return goal;
      }
    }
    return null;
  }

  final String name;
  final int targetPaise;

  /// Oldest first.
  final List<SetAside> aside;

  int get asidePaise => aside.fold(0, (sum, a) => sum + a.paise);
  int get leftPaise => asidePaise >= targetPaise ? 0 : targetPaise - asidePaise;
  bool get isReached => leftPaise == 0;

  /// Whether [paise] more still fits in what the app can add up.
  bool canAdd(int paise) => paise > 0 && asidePaise + paise <= maxAmountPaise;

  SavingsGoal withAside(List<SetAside> aside) =>
      SavingsGoal(name: name, targetPaise: targetPaise, aside: List.unmodifiable(aside));

  Map<String, dynamic> toJson() => {
    'name': name,
    'target_paise': targetPaise,
    if (aside.isNotEmpty) 'aside': [for (final a in aside) a.toJson()],
  };
}
