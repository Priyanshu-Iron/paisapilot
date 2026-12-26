import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'voice_demo.dart';
import 'words.dart';

/// Tells the screens below it that the phone is pretend. Only the browser demo has one.
class Pretending extends InheritedWidget {
  const Pretending({required this.sarvam, required this.voice, required super.child, super.key});

  /// Whether Sarvam and the gateway are pretend too. False in a build with a real gateway.
  final bool sarvam;

  /// The voice samples, which the phone app doesn't have.
  final VoiceDemo voice;

  static Pretending? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Pretending>();

  /// Whether answers here are prepared examples.
  static bool ofSarvam(BuildContext context) => of(context)?.sarvam ?? false;

  @override
  bool updateShouldNotify(Pretending oldWidget) =>
      sarvam != oldWidget.sarvam || voice != oldWidget.voice;
}

/// Says which part of a screen is pretend. Takes no space in the phone app.
class DemoNote extends StatelessWidget {
  const DemoNote(this.strings, this.text, {this.aboutSarvam = false, super.key});
  final Strings strings;
  final String Function(DemoWords words) text;

  /// Left out when a real gateway answers.
  final bool aboutSarvam;

  @override
  Widget build(BuildContext context) {
    final pretending = Pretending.of(context);
    if (pretending == null || aboutSarvam && !pretending.sarvam) return const SizedBox.shrink();
    return Panel(
      color: Quiet.amber,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Quiet.amberInk, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Speech(
              strings,
              child: Text(
                text(DemoWords.of(strings)),
                style: const TextStyle(color: Quiet.amberInk),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
