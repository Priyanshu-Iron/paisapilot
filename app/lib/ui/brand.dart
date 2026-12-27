import 'package:material_ui/material_ui.dart';

import 'theme.dart';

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
    if (MediaQuery.disableAnimationsOf(context)) {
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

    // It turns about the middle of its cutout.
    final turn = (1 - _needle.transform(course.value)) * -1.9;
    canvas
      ..translate(53, 51)
      ..rotate(turn)
      ..translate(-53, -51);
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
              if (MediaQuery.disableAnimationsOf(context))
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
