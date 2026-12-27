import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../capture/device_capture.dart';
import '../capture/evening_reminder.dart';
import '../capture/recap_tile.dart';
import '../demo/pretending.dart';
import '../discovery/upi_discovery.dart';
import 'ai_choice.dart';
import 'assistant_settings.dart';
import 'capture_settings.dart';
import 'language_picker.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> eraseWithCapture(
  BuildContext context,
  LedgerController controller,
  DeviceCapture? capture,
  Strings s,
) async {
  final session = controller.generation;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => Speech(
      s.safety,
      child: AlertDialog(
        scrollable: true,
        title: Text(s.eraseTitle),
        content: Text([s.eraseDetail, if (capture != null) s.eraseAndroid].join(' ')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s.keep)),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Quiet.red),
            child: Text(s.erase),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true || !context.mounted || session != controller.generation) return;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..removeCurrentSnackBar();
  try {
    if (capture == null) {
      await controller.eraseAll();
    } else {
      await capture.forget(eraseLedger: true);
    }
  } on Object {
    // DeviceApp owns recovery after it disposes this navigation stack.
    if (context.mounted && session == controller.generation) showMessage(context, s.eraseFailed);
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.controller,
    this.capture,
    this.discovery,
    this.reminder,
    this.tile,
    super.key,
  }) : assert(capture == null || discovery != null);
  final LedgerController controller;
  final DeviceCapture? capture;

  /// Always set when [capture] is.
  final UpiDiscovery? discovery;

  /// Null where nothing can be recorded.
  final EveningReminder? reminder;
  final RecapTile? tile;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final s = Strings.of(controller.data.language);
      final session = controller.generation;
      bool active() => context.mounted && !controller.erasing && session == controller.generation;
      return Speech(
        s.safety,
        child: Scaffold(
          appBar: AppBar(title: Speech(s, child: Text(s.settings))),
          body: ScreenBody(
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Language / भाषा', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    LanguagePicker(controller: controller),
                  ],
                ),
              ),
              if (capture case final capture?) ...[
                DemoNote(s, (w) => w.phone),
                CaptureSettings(capture: capture, controller: controller, discovery: discovery!),
              ],
              if (reminder case final reminder?) _ReminderPanel(reminder, s),
              if (tile case final tile?) _TilePanel(tile, s),
              if (controller.offersAiChoice) ...[
                Text(s.assistant, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                AiChoice(controller: controller),
                const SizedBox(height: 18),
              ] else
                AssistantSettings(controller: controller),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.yourData, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    if (kIsWeb)
                      const Text('Sample data is kept in memory for this session.')
                    else ...[
                      Text(s.localBody),
                      Text(capture == null ? s.iosBackup : s.androidBackup),
                    ],
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        if (active()) eraseWithCapture(context, controller, capture, s);
                      },
                      style: TextButton.styleFrom(foregroundColor: Quiet.red),
                      child: Text(s.erase),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ReminderPanel extends StatelessWidget {
  const _ReminderPanel(this.reminder, this.strings);
  final EveningReminder reminder;
  final Strings strings;

  static String _clock(DayTime at) =>
      '${'${at.hour}'.padLeft(2, '0')}:${'${at.minute}'.padLeft(2, '0')}';

  Future<void> _turnOn(BuildContext context, DayTime at) async {
    if (!await reminder.turnOn(at) && context.mounted) {
      showMessage(context, strings.remindBlocked);
    }
  }

  Future<void> _change(BuildContext context, DayTime at) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: at.hour, minute: at.minute),
    );
    if (picked == null || !context.mounted) return;
    await _turnOn(context, (hour: picked.hour, minute: picked.minute));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: reminder,
    builder: (context, _) {
      final at = reminder.at;
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(strings.remindTitle, style: Theme.of(context).textTheme.titleMedium),
              subtitle: Text(at == null ? strings.remindDetail : strings.remindAt(_clock(at))),
              value: at != null,
              onChanged: (on) => on ? _turnOn(context, EveningReminder.usual) : reminder.turnOff(),
            ),
            if (at != null)
              TextButton(onPressed: () => _change(context, at), child: Text(strings.remindChange)),
          ],
        ),
      );
    },
  );
}

class _TilePanel extends StatelessWidget {
  const _TilePanel(this.tile, this.strings);
  final RecapTile tile;
  final Strings strings;

  Future<void> _add(BuildContext context) async {
    final added = await tile.add();
    // Someone who just said no to Android doesn't need to hear about it.
    if (added == false || !context.mounted) return;
    showMessage(context, added == null ? strings.tileByHand : strings.tileAdded);
  }

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.tileTitle, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(strings.tileDetail),
        if (tile.canAdd)
          TextButton(onPressed: () => _add(context), child: Text(strings.tileAdd))
        else ...[
          const SizedBox(height: 4),
          Text(strings.tileByHand),
        ],
      ],
    ),
  );
}
