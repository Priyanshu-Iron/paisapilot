import 'package:flutter/widgets.dart' show StringCharacters;

import 'money.dart';

/// Something the person wants to save for. A target they typed, never a measure of money saved.
class SavingsGoal {
  const SavingsGoal({required this.name, required this.targetPaise});

  static const maxNameLength = 40;

  static SavingsGoal? tryParse(Object? json) {
    if (json case {'name': final String name, 'target_paise': final int target}) {
      final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (clean.isNotEmpty &&
          clean.characters.length <= maxNameLength &&
          target > 0 &&
          target <= maxAmountPaise) {
        return SavingsGoal(name: clean, targetPaise: target);
      }
    }
    return null;
  }

  final String name;
  final int targetPaise;

  Map<String, dynamic> toJson() => {'name': name, 'target_paise': targetPaise};
}
