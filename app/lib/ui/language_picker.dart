import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../domain/setup.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Switches language as soon as the choice is saved, and says how much of the app is in it.
class LanguagePicker extends StatefulWidget {
  const LanguagePicker({required this.controller, this.onSelect, super.key});
  final LedgerController controller;
  final ValueChanged<AppLanguage>? onSelect;

  @override
  State<LanguagePicker> createState() => _LanguagePickerState();
}

class _LanguagePickerState extends State<LanguagePicker> with SavesChanges<LanguagePicker> {
  @override
  Widget build(BuildContext context) {
    final current = widget.controller.data.language;
    final s = Strings.of(current);
    final choices = [
      for (final language in AppLanguage.values)
        _Choice(
          language: language,
          selected: language == current,
          onTap: () {
            if (!mounted || saving || widget.controller.erasing) return;
            if (widget.onSelect case final select?) {
              select(language);
            } else {
              store(() => widget.controller.chooseLanguage(language));
            }
          },
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Quiet.sage,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Wrap(children: choices),
          ),
        ),
        if (saveFailed) SaveFailed(s.saveFailed),
        const SizedBox(height: 8),
        Speech(
          s,
          child: Text(s.languageCoverage, style: const TextStyle(color: Quiet.muted)),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.language, required this.selected, required this.onTap});
  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      localeForSubtree: Locale(language.code),
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: selected ? Quiet.forest : Colors.transparent,
          foregroundColor: selected ? Colors.white : const Color(0xFF071D1A),
          textStyle: Theme.of(context).textTheme.bodyLarge!
              .copyWith(fontSize: 17, fontWeight: FontWeight.w800),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const Icon(Icons.check, size: 18, color: Quiet.lime),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(language.label)),
          ],
        ),
      ),
    ),
  );
}
