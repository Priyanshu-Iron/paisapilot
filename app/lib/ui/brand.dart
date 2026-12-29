import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Android calls it removing animations, and iPhone reducing motion.
bool wantsLessMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context);

/// The PaisaPilot mark, drawn from the paths in docs/branding/paisapilot.svg.
class BrandMark extends StatelessWidget {
  const BrandMark({required this.size, super.key});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _MarkPainter());
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 96);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 96, 96), const Radius.circular(20)),
      Paint()..color = Quiet.teal,
    );
    _drawLines(canvas, from: 16);
    _drawNeedle(canvas, behind: Quiet.teal);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}

/// The two ledger lines, on a 96 by 96 grid. They end at a slant, beside the needle.
void _drawLines(Canvas canvas, {required double from}) {
  _drawTopLine(canvas, from: from);
  _drawBottomLine(canvas, from: from);
}

void _drawTopLine(Canvas canvas, {required double from, double opacity = 1}) => canvas.drawPath(
  Path()
    ..moveTo(from, 20)
    ..lineTo(53, 20)
    ..quadraticBezierTo(60, 20, 65, 23)
    ..lineTo(48, 32)
    ..lineTo(from, 32)
    ..close(),
  _paint(Quiet.mint, opacity),
);

void _drawBottomLine(Canvas canvas, {required double from, double opacity = 1}) => canvas.drawPath(
  _shape([(from, 40), (35, 40), (29, 52), (from, 52)]),
  _paint(Quiet.mint, opacity),
);

Paint _paint(Color color, double opacity) => Paint()..color = color.withValues(alpha: opacity);

/// Turns the needle about the middle of its cutout.
void _turn(Canvas canvas, double by) => canvas
  ..translate(53, 51)
  ..rotate(by)
  ..translate(-53, -51);

/// The needle, its shaded side and the cutout, which shows what is [behind] it.
void _drawNeedle(Canvas canvas, {required Color behind, double opacity = 1}) => canvas
  ..drawPath(_shape(const [(24, 80), (44, 42), (82, 22), (62, 60)]), _paint(Quiet.mint, opacity))
  ..drawPath(_shape(const [(24, 80), (44, 42), (53, 51)]), _paint(Quiet.bars[1], opacity))
  ..drawPath(_shape(const [(44, 42), (62, 60), (50, 56)]), _paint(behind, opacity));

Path _shape(List<(double, double)> points) =>
    Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);

/// The mark as large as the screen allows. Its ledger lines run in from the edge of the screen and
/// the needle swings round to its course, once.
class BrandHero extends StatefulWidget {
  const BrandHero({this.height = 260, super.key});
  final double height;

  @override
  State<BrandHero> createState() => _BrandHeroState();
}

class _BrandHeroState extends State<BrandHero> with SingleTickerProviderStateMixin {
  late final _course = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (wantsLessMotion(context)) {
      _course.value = 1;
    } else if (_course.isDismissed) {
      _course.forward();
    }
  }

  @override
  void dispose() {
    _course.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.fromHeight(widget.height), painter: _HeroPainter(_course)),
  );
}

class _HeroPainter extends CustomPainter {
  _HeroPainter(this.course) : super(repaint: course);
  final Animation<double> course;

  static const _lines = Interval(0, .55, curve: Curves.easeOutCubic);
  static const _needle = Interval(.15, 1, curve: Curves.easeOutBack);

  @override
  void paint(Canvas canvas, Size size) {
    // The lines start at the left edge, however wide the screen is. Only what the mark itself uses
    // of its grid is given room: from 16 to 84 across, and from 16 to 84 down. On its way round the
    // needle reaches a little past that, into the space above and below.
    final scale = size.height / 68;
    final left = size.width - 20 - 84 * scale;
    canvas
      ..translate(left, -16 * scale)
      ..scale(scale);
    final edge = -left / scale;

    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(edge, 0, edge + (66 - edge) * _lines.transform(course.value), 96));
    _drawLines(canvas, from: edge);
    canvas.restore();

    _turn(canvas, (1 - _needle.transform(course.value)) * -1.9);
    _drawNeedle(canvas, behind: Quiet.forest);
  }

  @override
  bool shouldRepaint(_HeroPainter oldDelegate) => oldDelegate.course != course;
}

/// Shown while the ledger is being opened again or erased, and by a build without [LaunchScreen].
/// It stays only as long as that takes. The language is inside the ledger, so this is in English.
class OpeningScreen extends StatelessWidget {
  const OpeningScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const BrandMark(size: 72),
              const SizedBox(height: 16),
              Text('PaisaPilot', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 24),
              if (wantsLessMotion(context))
                const Text('Opening your ledger')
              else
                const SizedBox.square(
                  dimension: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    semanticsLabel: 'Opening your ledger',
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The phone's own icons at the top, for a dark page and for a light one.
const lightIcons = SystemUiOverlayStyle(
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);
const darkIcons = SystemUiOverlayStyle(
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: true,
);

/// The whole screen for a second when the app starts: the ledger lines slide in, the needle swings
/// onto its course, the name appears, and it all holds still before it fades into the app.
///
/// It begins as the plain teal that the phone's own launch screen shows, so the two look like one.
/// The ledger opens meanwhile. If that takes longer, the finished logo waits for it. With motion
/// reduced nothing moves and nothing waits. Flutter draws it at the rate the display is running.
class LaunchScreen extends StatefulWidget {
  const LaunchScreen({
    required this.ready,
    required this.onSettled,
    required this.onDone,
    super.key,
  });

  /// Whether there is something under it to show.
  final bool ready;

  /// The logo holds still from here on, so a slow frame can't be seen. The time to build the app.
  final VoidCallback onSettled;
  final VoidCallback onDone;

  static const _stay = Duration(milliseconds: 800);
  static const _leave = Duration(milliseconds: 200);

  /// How much of [_stay] the logo moves for.
  static const _moving = .8;

  /// How long the finished logo waits for the ledger before it says so.
  static const _patience = Duration(milliseconds: 700);

  @visibleForTesting
  static double courseOf(Element launch) =>
      ((launch as StatefulElement).state as _LaunchScreenState)._course.value;

  @override
  State<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends State<LaunchScreen> with TickerProviderStateMixin {
  late final _course = AnimationController(vsync: this, duration: LaunchScreen._stay);
  late final _exit = AnimationController(vsync: this, duration: LaunchScreen._leave);
  late final _grow = _part(0, LaunchScreen._moving, Curves.easeOutCubic);
  late final _name = _part(.42, LaunchScreen._moving, Curves.easeOutCubic);
  Timer? _patience;
  var _settled = false;
  var _still = false;
  var _slow = false;
  var _leaving = false;

  CurvedAnimation _part(double from, double to, Curve curve) => CurvedAnimation(
    parent: _course,
    curve: Interval(from, to, curve: curve),
  );

  @override
  void initState() {
    super.initState();
    _course.addListener(() {
      if (_course.value >= LaunchScreen._moving) _settle();
    });
    // From the first frame that is on the screen, not from while it is being made.
    _afterFrame(() {
      if (!_still) _course.forward().whenComplete(_rest);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still || !wantsLessMotion(context)) return;
    _still = _slow = true;
    _afterFrame(_rest);
  }

  @override
  void didUpdateWidget(LaunchScreen old) {
    super.didUpdateWidget(old);
    if (widget.ready && !old.ready) _afterFrame(_leave);
  }

  void _afterFrame(VoidCallback then) =>
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? then() : null);

  void _settle() {
    if (_settled) return;
    _settled = true;
    widget.onSettled();
  }

  /// The logo is finished.
  void _rest() {
    _settle();
    if (widget.ready) return _leave();
    _patience ??= Timer(LaunchScreen._patience, () => setState(() => _slow = true));
  }

  void _leave() {
    if (_still) return widget.onDone();
    if (_leaving || !_course.isCompleted) return;
    _patience?.cancel();
    setState(() => _leaving = true);
    _exit.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _patience?.cancel();
    _grow.dispose();
    _name.dispose();
    _course.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final course = _still ? kAlwaysCompleteAnimation : _course;
    final grow = _still ? kAlwaysCompleteAnimation : _grow;
    final name = _still ? kAlwaysCompleteAnimation : _name;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The bar at the bottom keeps its own background off until the page has gone.
      value: lightIcons.copyWith(statusBarIconBrightness: _leaving ? Brightness.dark : null),
      // Until then the page stops every tap, because nobody can see what they would hit.
      child: IgnorePointer(
        ignoring: _leaving,
        child: ExcludeSemantics(
          excluding: widget.ready,
          child: Theme(
            data: quietTheme(),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: FadeTransition(
                opacity: ReverseAnimation(_exit),
                child: ColoredBox(
                  color: Quiet.teal,
                  child: SafeArea(
                    child: LayoutBuilder(
                      builder: (context, box) => Center(
                        child: ScaleTransition(
                          scale: _exit.drive(Tween(begin: 1, end: 1.06)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // As much above the logo as the wait takes below it.
                              const SizedBox(height: 52),
                              ScaleTransition(
                                scale: grow.drive(Tween(begin: .86, end: 1)),
                                child: CustomPaint(
                                  size: Size.square(min(200, box.maxHeight * .4)),
                                  painter: _LaunchPainter(course),
                                ),
                              ),
                              FadeTransition(
                                opacity: name,
                                child: SlideTransition(
                                  position: name.drive(
                                    Tween(begin: const Offset(0, .3), end: Offset.zero),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 24),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'PaisaPilot',
                                        style: Theme.of(context).textTheme.headlineMedium!
                                            .copyWith(color: Colors.white, fontSize: 34),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              SizedBox(height: 28, child: _slow ? _wait() : null),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wait() => _still
      ? const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Opening your ledger', style: TextStyle(color: Quiet.mint)),
        )
      : const SizedBox.square(
          dimension: 28,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: Quiet.mint,
            semanticsLabel: 'Opening your ledger',
          ),
        );
}

/// The mark without its square, which is as teal as the screen.
class _LaunchPainter extends CustomPainter {
  _LaunchPainter(this.course) : super(repaint: course);
  final Animation<double> course;

  static const _top = Interval(0, .45, curve: Curves.easeOutCubic);
  static const _bottom = Interval(.1, .55, curve: Curves.easeOutCubic);
  static const _appear = Interval(.05, .25);

  /// Sets off gently, goes a little past its course and comes back.
  static const _swing = Interval(.1, LaunchScreen._moving, curve: Cubic(.5, 0, .25, 1.3));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 96);
    for (final (part, draw) in [(_top, _drawTopLine), (_bottom, _drawBottomLine)]) {
      final there = part.transform(course.value);
      canvas
        ..save()
        ..translate((there - 1) * 40, 0);
      draw(canvas, from: 16, opacity: there);
      canvas.restore();
    }
    final there = _appear.transform(course.value);
    if (there == 0) return;
    _turn(canvas, (1 - _swing.transform(course.value)) * -2.4);
    _drawNeedle(canvas, behind: Quiet.teal, opacity: there);
  }

  @override
  bool shouldRepaint(_LaunchPainter oldDelegate) => oldDelegate.course != course;
}
