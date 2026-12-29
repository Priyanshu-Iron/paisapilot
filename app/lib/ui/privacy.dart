import 'package:material_ui/material_ui.dart';

import '../domain/setup.dart' show AppLanguage;
import '../privacy_policy.dart';
import 'brand.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Says in a person's own language that what follows is in English. Shows nothing if it isn't.
class EnglishNote extends StatelessWidget {
  /// Over words from [Strings.safety].
  EnglishNote(Strings strings, {super.key})
    : _strings = identical(strings.safety, strings) ? null : strings;

  /// Over words that are in English whatever the app's language is.
  EnglishNote.over(BuildContext context, {super.key}) : _strings = _of(context);

  static Strings? _of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    final language = AppLanguage.values.where((l) => l.code == code).firstOrNull;
    return language == null || language == AppLanguage.english ? null : Strings.of(language);
  }

  final Strings? _strings;

  @override
  Widget build(BuildContext context) => switch (_strings) {
    null => const SizedBox.shrink(),
    final s => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Speech(
        s,
        child: DecoratedBox(
          decoration: BoxDecoration(color: Quiet.sage, borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.translate, size: 20, color: Quiet.teal),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(s.inEnglish, style: const TextStyle(color: Quiet.ink)),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  };
}

/// Opens the policy. It is part of the app, so it needs no internet.
class PrivacyLink extends StatelessWidget {
  const PrivacyLink(this.strings, {this.color, super.key});
  final Strings strings;
  final Color? color;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      style: color == null ? null : TextButton.styleFrom(foregroundColor: color),
      onPressed: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => PrivacyScreen(strings))),
      child: Text(strings.privacyPolicy),
    ),
  );
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen(this.strings, {super.key});
  final Strings strings;

  @override
  Widget build(BuildContext context) {
    final hindi = strings.language == AppLanguage.hindi;
    final large = Theme.of(context).textTheme.titleLarge;
    return Speech(
      strings.safety,
      child: Scaffold(
        appBar: AppBar(title: Text(strings.privacyPolicy)),
        body: SafeArea(
          child: ScreenBody(
            children: [
              EnglishNote(strings),
              Text(
                policyDated(hindi: hindi),
                style: const TextStyle(color: Quiet.muted),
              ),
              for (final section in hindi ? hindiPolicy : englishPolicy) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 26, bottom: 4),
                  child: Semantics(header: true, child: Text(section.title, style: large)),
                ),
                for (final line in section.text) _Line(line),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: text.startsWith('• ')
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ExcludeSemantics(child: Text('•')),
              const SizedBox(width: 10),
              Expanded(child: Text(text.substring(2))),
            ],
          )
        : Text(text),
  );
}

/// Comes before payment alerts are turned on and before Android's access settings are opened. Pops
/// true only for a tap on the button that agrees. Going back means no.
class AlertsConsentScreen extends StatelessWidget {
  const AlertsConsentScreen(this.strings, {super.key});
  final Strings strings;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    return Speech(
      s.safety,
      child: Scaffold(
        body: SafeArea(
          child: ActionPage(
            action: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(s.agree, textAlign: TextAlign.center),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(s.notNow),
              ),
            ],
            children: [
              EnglishNote(s),
              _Heading(s.consentTitle),
              for (final line in s.alertsDisclosure) _Paragraph(line),
              PrivacyLink(s),
            ],
          ),
        ),
      ),
    );
  }
}

/// What someone who used an older version is told once. With payment alerts on it asks whether they
/// may still be read, because this says more about them than the older version did.
class PrivacyNewsScreen extends StatefulWidget {
  const PrivacyNewsScreen({
    required this.strings,
    required this.alerts,
    required this.busy,
    required this.onKeep,
    required this.onTurnOff,
    required this.onDone,
    super.key,
  });
  final Strings strings;

  /// Whether alerts of any app are on.
  final bool alerts;
  final bool busy;
  final VoidCallback onKeep;

  /// False if it couldn't be confirmed.
  final Future<bool> Function() onTurnOff;
  final VoidCallback onDone;

  @override
  State<PrivacyNewsScreen> createState() => _PrivacyNewsScreenState();
}

class _PrivacyNewsScreenState extends State<PrivacyNewsScreen> {
  var _failed = false;

  Future<void> _turnOff() async {
    setState(() => _failed = false);
    final off = await widget.onTurnOff();
    if (!off && mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final asks = widget.alerts || _failed;
    return Speech(
      s.safety,
      child: Scaffold(
        body: SafeArea(
          child: ActionPage(
            action: [
              if (_failed) SaveFailed(s.alertsStillOn),
              if (asks) ...[
                FilledButton(
                  onPressed: widget.busy ? null : widget.onKeep,
                  child: Text(s.keepReading, textAlign: TextAlign.center),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: widget.busy ? null : _turnOff,
                  child: Text(s.turnAlertsOff, textAlign: TextAlign.center),
                ),
              ] else
                FilledButton(
                  onPressed: widget.busy ? null : widget.onDone,
                  child: Text(s.safety.gotIt),
                ),
            ],
            children: [
              EnglishNote(s),
              const Align(alignment: Alignment.centerLeft, child: BrandMark(size: 40)),
              const SizedBox(height: 16),
              _Heading(s.privacyNewsTitle),
              _Paragraph(s.privacyNewsBody),
              if (asks) ...[
                _Subheading(s.alertsTitle),
                _Paragraph(s.alertsStillRead),
                for (final line in s.alertsDisclosure) _Paragraph(line),
                _Paragraph(s.alertsOffNote),
              ],
              _Subheading(s.assistant),
              _Paragraph(s.privacyNewsSarvam),
              _Paragraph(s.privacyNewsReadBack),
              PrivacyLink(s),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.headlineMedium!.copyWith(height: 1.35)),
  );
}

class _Subheading extends StatelessWidget {
  const _Subheading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 12), child: Text(text));
}
