import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Android calls it removing animations, and iPhone reducing motion.
bool wantsLessMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context);

/// The PaisaPilot mark, drawn from the paths in docs/branding/paisapilot.svg.
class BrandMark extends StatelessWidget {
  const BrandMark({required this.size, this.swing, super.key});
  final double size;

  /// Takes the needle off its course and back, as it goes from 0 to 1.
  final Animation<double>? swing;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _MarkPainter(swing));
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.swing) : super(repaint: swing);
  final Animation<double>? swing;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 96);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 96, 96), const Radius.circular(20)),
      Paint()..color = Quiet.teal,
    );
    _drawLines(canvas, from: 16);
    if (swing case final swing?) _turn(canvas, -.9 * sin(pi * swing.value));
    _drawNeedle(canvas, behind: Quiet.teal);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => oldDelegate.swing != swing;
}

/// The two ledger lines, on a 96 by 96 grid. They end at a slant, beside the needle.
void _drawLines(Canvas canvas, {required double from}) {
  final mint = Paint()..color = Quiet.mint;
  canvas
    ..drawPath(
      Path()
        ..moveTo(from, 20)
        ..lineTo(53, 20)
        ..quadraticBezierTo(60, 20, 65, 23)
        ..lineTo(48, 32)
        ..lineTo(from, 32)
        ..close(),
      mint,
    )
    ..drawPath(_shape([(from, 40), (35, 40), (29, 52), (from, 52)]), mint);
}

/// Turns the needle about the middle of its cutout.
void _turn(Canvas canvas, double by) => canvas
  ..translate(53, 51)
  ..rotate(by)
  ..translate(-53, -51);

/// The needle, its shaded side and the cutout, which shows what is [behind] it.
void _drawNeedle(Canvas canvas, {required Color behind}) => canvas
  ..drawPath(_shape(const [(24, 80), (44, 42), (82, 22), (62, 60)]), Paint()..color = Quiet.mint)
  ..drawPath(_shape(const [(24, 80), (44, 42), (53, 51)]), Paint()..color = Quiet.bars[1])
  ..drawPath(_shape(const [(44, 42), (62, 60), (50, 56)]), Paint()..color = behind);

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

/// Shown while the ledger opens, on the same background as the phone's launch screen. It stays
/// only as long as opening takes. The language is inside the ledger, so this is in English.
class OpeningScreen extends StatelessWidget {
  const OpeningScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: _OpeningLayout(
      mark: const BrandMark(size: _openingMark),
      below: wantsLessMotion(context)
          ? const Text('Opening your ledger')
          : const SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                semanticsLabel: 'Opening your ledger',
              ),
            ),
    ),
  );
}

const _openingMark = 72.0;

class _OpeningLayout extends StatelessWidget {
  const _OpeningLayout({required this.mark, required this.below});
  final Widget mark;
  final Widget below;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            mark,
            const SizedBox(height: 16),
            Text('PaisaPilot', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 24),
            below,
          ],
        ),
      ),
    ),
  );
}

/// Takes the [OpeningScreen] away from the screen that is ready under it: the needle swings once
/// while the page clears. The screen below can be used and read out from the first frame, so
/// nothing waits for this. Flutter draws it at whatever rate the phone's display is running.
class OpeningReveal extends StatefulWidget {
  const OpeningReveal({required this.onDone, super.key});
  final VoidCallback onDone;

  @override
  State<OpeningReveal> createState() => _OpeningRevealState();
}

class _OpeningRevealState extends State<OpeningReveal> with SingleTickerProviderStateMixin {
  late final _course = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final _page = _part(0, .6, Curves.easeOut);
  late final _mark = _part(.35, 1, Curves.easeIn);
  late final _swing = _part(0, .9, Curves.easeInOut);

  CurvedAnimation _part(double from, double to, Curve curve) => CurvedAnimation(
    parent: _course,
    curve: Interval(from, to, curve: curve),
  );

  @override
  void initState() {
    super.initState();
    _course.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    for (final part in [_page, _mark, _swing]) {
      part.dispose();
    }
    _course.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Theme(
        data: quietTheme(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            fit: StackFit.expand,
            children: [
              FadeTransition(
                opacity: ReverseAnimation(_page),
                child: const ColoredBox(color: Quiet.canvas),
              ),
              FadeTransition(
                opacity: ReverseAnimation(_mark),
                child: _OpeningLayout(
                  mark: ScaleTransition(
                    scale: _mark.drive(Tween(begin: 1, end: 1.25)),
                    child: BrandMark(size: _openingMark, swing: _swing),
                  ),
                  below: const SizedBox.square(dimension: 28),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
