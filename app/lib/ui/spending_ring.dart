import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../domain/entry.dart';
import '../domain/money.dart';
import 'theme.dart';

/// Eight colours that stay apart next to each other in any order, also for people who can't tell
/// red from green. Change them only together, and check every pair again.
const _rose = Color(0xFFED4D6F);
const _blue = Color(0xFF1947BF);
const _green = Color(0xFF77BF1B);
const _pink = Color(0xFFEF83F9);
const _olive = Color(0xFF8A7720);
const _teal = Color(0xFF1392AB);
const _violet = Color(0xFF8268EF);
const _purple = Color(0xFF963183);

/// For what isn't one thing.
const _other = Color(0xFF424A45);
const _unknown = Color(0xFFB7C0BB);

/// A category has one colour everywhere, whatever its size or the period.
Color categoryColor(Category category) => switch (category) {
  Category.food => _rose,
  Category.travel => _blue,
  Category.groceries => _green,
  Category.shopping => _pink,
  Category.utilities => _olive,
  Category.health => _teal,
  Category.education => _violet,
  Category.entertainment => _purple,
  Category.other => _other,
  Category.uncategorised => _unknown,
};

const _platformColors = {
  PaymentPlatform.phonePe: _violet,
  PaymentPlatform.googlePay: _blue,
  PaymentPlatform.paytm: _teal,
  PaymentPlatform.bhim: _olive,
  PaymentPlatform.card: _pink,
  PaymentPlatform.cash: _green,
  PaymentPlatform.bankTransfer: _purple,
  PaymentPlatform.other: _other,
  PaymentPlatform.unknown: _unknown,
};

/// The colour of each of [names], which are all the ways of paying in the ledger, so that a period
/// or a filter doesn't change one. A bank's own app has no fixed colour. It gets one that nothing
/// in this ledger uses, and the last few share one if there are too many.
Map<String, Color> paidViaColors(Set<String> names) {
  final colors = {
    for (final MapEntry(key: platform, value: color) in _platformColors.entries)
      if (names.contains(platform.label)) platform.label: color,
  };
  final free = [
    _rose,
    for (final color in _platformColors.values)
      if (color != _other && color != _unknown && !colors.containsValue(color)) color,
  ].iterator;
  for (final name in names.where((name) => !colors.containsKey(name)).toList()..sort()) {
    colors[name] = free.moveNext() ? free.current : _rose;
  }
  return colors;
}

/// One part of the spending.
typedef RingPart = ({String name, int paise, String payments, Color color, VoidCallback onTap});

/// Where the money went, as a ring and as a list with every name, amount and share. The list goes
/// around the ring from the top, so nobody has to tell the colours apart.
class SpendingRing extends StatelessWidget {
  const SpendingRing(this.parts, {super.key});

  /// Not empty, all above zero, and largest first.
  final List<RingPart> parts;

  static const _size = 192.0;

  @override
  Widget build(BuildContext context) {
    final all = parts.fold(0, (sum, part) => sum + part.paise);
    final ring = Center(
      child: SizedBox.square(
        dimension: _size,
        // The list says all of this in words.
        child: ExcludeSemantics(
          child: GestureDetector(
            onTapUp: (tap) => _partAt(tap.localPosition)?.onTap(),
            child: CustomPaint(
              painter: _RingPainter(parts, Theme.of(context).textTheme.bodyMedium!),
              child: Center(
                child: SizedBox(
                  width: _size - 2 * _RingPainter.thickness - 20,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(formatPaise(all), style: amountStyle.copyWith(fontSize: 22)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final part in parts) _PartRow(part, _shareOf(part.paise, all))],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: LayoutBuilder(
        builder: (context, size) => size.maxWidth >= 480
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ring,
                  const SizedBox(width: 24),
                  Expanded(child: list),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [ring, const SizedBox(height: 10), list],
              ),
      ),
    );
  }

  static String _shareOf(int paise, int all) {
    final share = (paise * 100 / all).round();
    return share == 0 ? '<1%' : '$share%';
  }

  RingPart? _partAt(Offset at) {
    final from = at - const Offset(_size / 2, _size / 2);
    if (from.distance > _size / 2 || from.distance < _size / 2 - _RingPainter.thickness - 8) {
      return null;
    }
    final turned = (from.direction + pi / 2) % (2 * pi);
    for (final (i, (start, sweep)) in _RingPainter.arcsOf(parts).indexed) {
      if (turned >= start && turned < start + sweep) return parts[i];
    }
    return null;
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.parts, this.text);
  final List<RingPart> parts;
  final TextStyle text;

  static const thickness = 34.0;
  static const _gap = 2.0;

  /// So that a sliver still shows that there is something.
  static const _least = pi / 60;

  /// Where each part starts and how far it goes, clockwise from the top.
  static List<(double, double)> arcsOf(List<RingPart> parts) {
    final all = parts.fold(0, (sum, part) => sum + part.paise);
    final wide = [for (final part in parts) max(part.paise / all * 2 * pi, _least)];
    final scale = 2 * pi / wide.fold(0.0, (sum, width) => sum + width);
    var start = 0.0;
    return [for (final width in wide) (start, _step(width * scale, (by) => start += by))];
  }

  static double _step(double width, void Function(double) add) {
    add(width);
    return width;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2 - thickness / 2;
    final center = size.center(Offset.zero);
    final all = parts.fold(0, (sum, part) => sum + part.paise);
    // The gap is a line in the card's own colour, as wide at the inside as at the outside.
    final gap = Paint()
      ..color = Colors.white
      ..strokeWidth = _gap;
    final arcs = arcsOf(parts);
    for (final (i, (start, sweep)) in arcs.indexed) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start - pi / 2,
        sweep,
        false,
        Paint()
          ..color = parts[i].color
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness,
      );
    }
    if (parts.length == 1) return;
    for (final (i, (start, sweep)) in arcs.indexed) {
      final edge = Offset.fromDirection(start - pi / 2);
      canvas.drawLine(
        center + edge * (radius - thickness / 2 - 1),
        center + edge * (radius + thickness / 2 + 1),
        gap,
      );
      final share = (parts[i].paise * 100 / all).round();
      if (share < 8) continue;
      // White or dark, whichever stands out more.
      final light = parts[i].color.computeLuminance() + .05;
      final dark = light / (Quiet.ink.computeLuminance() + .05) > 1.05 / light;
      final label = TextPainter(
        text: TextSpan(
          text: '$share%',
          style: text.copyWith(
            fontSize: 12,
            height: 1,
            fontWeight: FontWeight.w700,
            color: dark ? Quiet.ink : Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final middle = center + Offset.fromDirection(start + sweep / 2 - pi / 2, radius);
      label
        ..paint(canvas, middle - label.size.center(Offset.zero))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.parts != parts || old.text != text;
}

class _PartRow extends StatelessWidget {
  const _PartRow(this.part, this.share);
  final RingPart part;
  final String share;

  @override
  Widget build(BuildContext context) {
    final name = Text(part.name, style: const TextStyle(fontSize: 16));
    final numbers = [
      Text(share, style: const TextStyle(color: Quiet.muted)),
      const SizedBox(width: 10),
      Text(formatPaise(part.paise), style: amountStyle.copyWith(fontSize: 16)),
    ];
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    return Semantics(
      // Or a ring with one part would be read together with its heading.
      container: true,
      button: true,
      label: '${part.name}, ${formatPaise(part.paise)}, $share, ${part.payments}',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: part.onTap,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: part.color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: large
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              name,
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(children: numbers),
                              ),
                            ],
                          )
                        : name,
                  ),
                  if (!large) ...[const SizedBox(width: 10), ...numbers],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
