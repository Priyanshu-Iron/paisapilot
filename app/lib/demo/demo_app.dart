import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/ledger_controller.dart';
import '../assistant/gateway.dart';
import '../assistant/own_key.dart';
import '../capture/alert_parser.dart';
import '../capture/device_capture.dart';
import '../data/ledger_store.dart';
import '../discovery/upi_discovery.dart';
import '../domain/entry.dart';
import '../domain/money.dart';
import '../domain/purpose_hints.dart';
import '../domain/setup.dart';
import '../domain/strategy.dart';
import '../ui/device_app.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'demo.dart';
import 'missed_page.dart';
import 'pretend_phone.dart';
import 'pretend_settings.dart';
import 'pretending.dart';
import 'voice_demo.dart';
import 'words.dart';

typedef DemoConnections = ({AssistantConnection? assistant, OwnKeyConnection? ownKey});

/// The phone app in a browser page, from its first launch, on a [PretendPhone].
///
/// Everything below the bar is [DeviceApp] itself. The bar only does what a phone would: start
/// over, bring in an alert, or arrive with a ledger that has been in use for a while.
class DemoApp extends StatefulWidget {
  const DemoApp({
    required this.week,
    required this.month,
    required this.monthLater,
    required this.phone,
    required this.hints,
    required this.strategies,
    required this.connect,
    required this.pretendSarvam,
    required this.voiceFor,
    required this.missed,
    super.key,
  });

  final Demo week;

  /// Four weeks of payments with habits in them, for Save.
  final Demo month;

  /// The seven days after [month], for a look at how a weekly plan went.
  final Demo monthLater;
  final PretendPhone phone;
  final PurposeHints hints;
  final StrategyCatalog strategies;

  /// Makes the ways to reach Sarvam, with the secrets in the given stores.
  final DemoConnections Function(CodeStore pass, CodeStore key) connect;

  /// Whether [connect] leads to prepared answers and not to a real gateway.
  final bool pretendSarvam;
  final VoiceDemo Function(LedgerController controller) voiceFor;

  /// Starts a visit to the "Missed payments" page, which has a ledger of its own.
  final MissedPayments Function() missed;

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late var _pass = MemoryCodeStore();
  late var _key = MemoryCodeStore();
  late _Session _session;
  var _ids = 0;
  var _played = 0;
  var _erased = 0;

  late var _at = widget.week;

  @override
  void initState() {
    super.initState();
    widget.phone.onOpenSettings = _openAccess;
    _session = _begin(const LedgerData());
  }

  @override
  void dispose() {
    widget.phone.onOpenSettings = null;
    super.dispose();
  }

  DateTime get _now => _at.now;

  String _newId() => 'demo-${++_ids}';

  _Session _begin(LedgerData data) {
    final (:assistant, :ownKey) = widget.connect(_pass, _key);
    final controller = LedgerController(
      store: MemoryLedgerStore(data),
      hints: widget.hints,
      strategies: widget.strategies,
      clock: () => _now,
      newId: _newId,
      parser: AlertParser(allowedSources: AlertParser.platforms.keys.toSet(), newId: _newId),
      assistant: assistant,
      ownKey: ownKey,
    );
    return _Session(controller, widget.voiceFor(controller));
  }

  LedgerController get _controller => _session.controller;
  Strings get _strings => Strings.of(_controller.data.language);
  DemoWords get _words => DemoWords.of(_strings);
  bool get _settingUp => _controller.data.setup != SetupStage.done;

  void _open(LedgerData data) {
    _session.voice.player.stop();
    setState(() => _session = _begin(data));
  }

  /// Keeps whatever was already added or chosen.
  void _loadWeek() {
    final data = _controller.data;
    if (_controller.erasing || widget.week.isIn(data.entries)) return;
    _open(
      data.copyWith(entries: [...widget.week.entries, ...data.entries], setup: SetupStage.done),
    );
  }

  /// Moves on to 30 November, with four weeks of payments in place of the sample week and alerts.
  /// What the person typed stays.
  void _loadMonth() {
    final data = _controller.data;
    if (_controller.erasing || _at != widget.week) return;
    final sample = {for (final e in widget.week.entries) e.id};
    // Said first, because the next session doesn't know the language until it has loaded.
    _say(_words.monthLoaded);
    _at = widget.month;
    _open(
      data.copyWith(
        entries: [
          ...widget.month.entries,
          for (final e in data.entries)
            if (e.source == EntrySource.manual && !sample.contains(e.id)) e,
        ],
        weekPlan: () => null,
        setup: SetupStage.done,
      ),
    );
  }

  /// Moves on seven days, to the review of a plan started on the 30th.
  void _skipWeek() {
    final data = _controller.data;
    if (_controller.erasing || _at != widget.month) return;
    _say(_words.weekSkipped);
    _at = widget.monthLater;
    _open(data.copyWith(entries: [...data.entries, ...widget.monthLater.entries]));
  }

  void _say(String words) => _messenger.currentState
    ?..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        // Clear of the app's own menu.
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
        content: Speech(_strings, child: Text(words)),
      ),
    );

  Future<void> _startAgain() async {
    final words = _words;
    if (!_settingUp) {
      final sure = await showDialog<bool>(
        context: _navigator.currentContext!,
        builder: (context) => Speech(
          _strings,
          child: AlertDialog(
            scrollable: true,
            title: Text(words.startAgain),
            content: Text(words.startAgainDetail),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(words.keepGoing),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(words.startAgain),
              ),
            ],
          ),
        ),
      );
      if (sure != true || !mounted) return;
    }
    widget.phone.reset();
    _pass = MemoryCodeStore();
    _key = MemoryCodeStore();
    _played = 0;
    _at = widget.week;
    _messenger.currentState?.clearSnackBars();
    _open(const LedgerData());
  }

  void _openAccess() => unawaited(
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => PretendAccessPage(phone: widget.phone, strings: _strings),
      ),
    ),
  );

  Future<void> _findMissed() async {
    _session.voice.player.stop();
    final visit = widget.missed();
    await visit.loaded;
    if (!mounted) return visit.dispose();
    final route = MaterialPageRoute<void>(builder: (_) => MissedPage(visit));
    unawaited(_navigator.currentState!.push(route));
    // The page is still on the screen while it slides away.
    await route.completed;
    visit.dispose();
  }

  Future<void> _about() => showDialog<void>(
    context: _navigator.currentContext!,
    builder: (context) => Speech(
      _strings,
      child: AlertDialog(
        scrollable: true,
        title: Text(_words.about),
        content: Text(
          [
            _words.aboutPhone,
            widget.pretendSarvam ? _words.aboutSarvam : _words.aboutGateway,
            _words.aboutData,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(_words.close)),
        ],
      ),
    ),
  );

  Future<void> _playAlert() async {
    final phone = widget.phone;
    final source = phone.alertSource;
    final text = Demo.alerts[_played];
    _messenger.currentState?.clearSnackBars();
    final read = await showModalBottomSheet<bool>(
      context: _navigator.currentContext!,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Quiet.canvas,
      builder: (_) => Speech(
        _strings,
        child: _SampleAlert(
          words: _words,
          app: AlertParser.platforms[source]!.label,
          text: text,
          allowed: phone.reads(source),
        ),
      ),
    );
    if (read != true || !mounted) return;
    final controller = _controller;
    if (!phone.reads(source)) await phone.allow(source);
    final before = {for (final e in controller.data.entries) e.id};
    await phone.post(text, source: source, at: Demo.alertTime(_played, _now));
    if (!mounted || !identical(controller, _controller)) return;
    setState(() => _played++);
    final added = controller.data.entries.where((e) => !before.contains(e.id)).firstOrNull;
    _say(
      added == null
          ? _words.alertIgnored
          : _words.alertRead(formatPaise(added.amountPaise), added.merchant),
    );
  }

  Widget _bar() {
    final data = _controller.data;
    // Erase everything in Settings also leads back to the first page.
    if (_controller.timesErased != _erased) {
      _erased = _controller.timesErased;
      _played = 0;
      _at = widget.week;
    }
    final settingUp = _settingUp;
    final loaded = _at != widget.week || widget.week.isIn(data.entries);
    final canPlay = !settingUp && _played < Demo.alerts.length;
    final canSkipWeek = _at == widget.month && data.weekPlan != null;
    final canLoadMonth = !settingUp && loaded && _at == widget.week;
    final playFirst = loaded || widget.phone.reads(widget.phone.alertSource);
    final (label, action) = settingUp
        ? (_words.skip, _loadWeek)
        : canSkipWeek
        ? (_words.skipWeek, _skipWeek)
        : !playFirst
        ? (_words.loadWeek, _loadWeek)
        // Once every alert has been played, moving on is what is left to do.
        : canPlay
        ? (_words.playAlert, _playAlert)
        : canLoadMonth
        ? (_words.loadMonth, _loadMonth)
        : (_words.playAlert, null);
    return _DemoBar(
      words: _words,
      label: label,
      onPressed: action,
      menu: {
        if (canPlay && label != _words.playAlert) _words.playAlert: _playAlert,
        if (!settingUp && !loaded && playFirst) _words.loadWeek: _loadWeek,
        if (canLoadMonth && label != _words.loadMonth) _words.loadMonth: _loadMonth,
        _words.missed: _findMissed,
        _words.startAgain: _startAgain,
        _words.about: _about,
      },
    );
  }

  @override
  Widget build(BuildContext context) => Pretending(
    sarvam: widget.pretendSarvam,
    voice: _session.voice,
    child: MaterialApp(
      title: 'PaisaPilot demo',
      debugShowCheckedModeBanner: false,
      theme: quietTheme(),
      builder: (_, page) => FlutterWords(_controller, child: page!),
      navigatorKey: _navigator,
      scaffoldMessengerKey: _messenger,
      home: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              ListenableBuilder(
                listenable: Listenable.merge([_controller, widget.phone]),
                builder: (context, _) => Speech(_strings, child: _bar()),
              ),
              Expanded(
                // Of its own, or the app's pages would hide the bar from screen readers.
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  child: ClipRect(
                    child: DeviceApp(
                      key: ObjectKey(_session),
                      controller: _controller,
                      capture: _session.capture,
                      discovery: _session.discovery,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// One launch of the app.
class _Session {
  _Session(this.controller, this.voice);
  final LedgerController controller;
  final VoiceDemo voice;
  late final capture = DeviceCapture(controller);
  final discovery = UpiDiscovery(supported: true);
}

class _DemoBar extends StatelessWidget {
  const _DemoBar({
    required this.words,
    required this.label,
    required this.onPressed,
    required this.menu,
  });
  final DemoWords words;
  final String label;
  final VoidCallback? onPressed;
  final Map<String, VoidCallback> menu;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Quiet.sage,
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 4, top: 4, bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Ends(
              children: [
                Text(
                  words.webDemo,
                  style: const TextStyle(
                    color: Quiet.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextButton(onPressed: onPressed, child: Text(label)),
              ],
            ),
          ),
          PopupMenuButton<VoidCallback>(
            tooltip: words.options,
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              for (final MapEntry(key: name, value: action) in menu.entries)
                PopupMenuItem(value: action, child: Text(name)),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SampleAlert extends StatelessWidget {
  const _SampleAlert({
    required this.words,
    required this.app,
    required this.text,
    required this.allowed,
  });
  final DemoWords words;
  final String app;
  final String text;
  final bool allowed;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            words.alertFrom(app),
            style: Theme.of(context).textTheme.headlineMedium!.copyWith(height: 1.35),
          ),
          const SizedBox(height: 14),
          Panel(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
          if (!allowed) ...[Text(words.alertsOff(app)), const SizedBox(height: 8)],
          Text(words.alertKept),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              allowed ? words.readAlert : words.allowAndRead,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(words.notNow)),
        ],
      ),
    ),
  );
}
