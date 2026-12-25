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
    final teal = Paint()..color = Quiet.teal;
    final mint = Paint()..color = Quiet.mint;
    final seafoam = Paint()..color = Quiet.bars[1];
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 96, 96), const Radius.circular(20)),
        teal,
      )
      // The two ledger lines.
      ..drawPath(
        Path()
          ..moveTo(16, 20)
          ..lineTo(53, 20)
          ..quadraticBezierTo(60, 20, 65, 23)
          ..lineTo(48, 32)
          ..lineTo(16, 32)
          ..close(),
        mint,
      )
      ..drawPath(_shape(const [(16, 40), (35, 40), (29, 52), (16, 52)]), mint)
      // The needle, its shaded side and the cutout.
      ..drawPath(_shape(const [(24, 80), (44, 42), (82, 22), (62, 60)]), mint)
      ..drawPath(_shape(const [(24, 80), (44, 42), (53, 51)]), seafoam)
      ..drawPath(_shape(const [(44, 42), (62, 60), (50, 56)]), teal);
  }

  static Path _shape(List<(double, double)> points) =>
      Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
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
