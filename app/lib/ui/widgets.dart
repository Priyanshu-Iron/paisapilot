import 'package:material_ui/material_ui.dart';

import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import 'theme.dart';

/// Keeps content readable on tablets and in a browser window.
class ScreenBody extends StatelessWidget {
  const ScreenBody({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth > 600
          ? (box.maxWidth - 560) / 2
          : (box.maxWidth < 360 ? 16.0 : 20.0);
      return ListView(padding: EdgeInsets.fromLTRB(side, 12, side, 32), children: children);
    },
  );
}

class Panel extends StatelessWidget {
  const Panel({required this.child, this.color = Colors.white, this.onTap, super.key});
  final Widget child;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: color == Colors.white ? const BorderSide(color: Quiet.border) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

/// Puts two things at opposite ends of a line, or on two lines when they don't fit.
class Ends extends StatelessWidget {
  const Ends({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: children,
    ),
  );
}

/// A coloured panel that opens something.
class LinkPanel extends StatelessWidget {
  const LinkPanel({
    required this.icon,
    required this.title,
    required this.detail,
    required this.color,
    required this.ink,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Color color;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    color: color,
    onTap: onTap,
    child: Row(
      children: [
        Icon(icon, color: ink),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium!.copyWith(color: ink)),
              Text(detail, style: TextStyle(color: ink)),
            ],
          ),
        ),
        Icon(Icons.chevron_right, color: ink),
      ],
    ),
  );
}

IconData iconFor(ResolvedEntry r) => switch (r) {
  ResolvedEntry(review: _?) => Icons.error_outline,
  ResolvedEntry(state: EntryState.refunded) => Icons.undo,
  ResolvedEntry(state: EntryState.notSpending) => Icons.swap_horiz,
  _ => switch (r.category) {
    Category.food => Icons.restaurant,
    Category.travel => Icons.directions_bus_outlined,
    Category.groceries => Icons.shopping_basket_outlined,
    Category.shopping => Icons.shopping_bag_outlined,
    Category.utilities => Icons.receipt_long_outlined,
    Category.health => Icons.favorite_outline,
    Category.education => Icons.menu_book_outlined,
    Category.entertainment => Icons.movie_outlined,
    _ => Icons.payments_outlined,
  },
};

/// A short word for where an entry stands. Colour is never the only signal.
String stateLabel(ResolvedEntry r) => switch (r.state) {
  _ when r.review != null => 'Review',
  EntryState.counted => 'Recorded',
  EntryState.refunded => 'Refund',
  EntryState.held => 'Review',
  EntryState.merged => 'Same payment',
  EntryState.duplicate => 'Duplicate',
  EntryState.pending => 'Pending',
  EntryState.failed => 'Failed',
  EntryState.notSpending => 'Not spending',
};

String reviewDetail(ResolvedEntry r) => switch (r.review) {
  ReviewReason.uncategorised => 'counted, needs a category',
  ReviewReason.possibleDuplicate => 'possible duplicate, not counted',
  ReviewReason.unclearType => 'may not be spending, not counted',
  ReviewReason.unclearStatus => 'may not have gone through, not counted',
  ReviewReason.unmatchedRefund => 'refund without a purchase, not counted',
  ReviewReason.conflictingDetails => 'details disagree, not counted',
  null => '',
};

class EntryRow extends StatelessWidget {
  const EntryRow({required this.item, required this.onTap, this.showDate = false, super.key});
  final ResolvedEntry item;
  final VoidCallback onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final review = item.review != null;
    final ink = review ? Quiet.amberInk : Quiet.ink;
    final quiet = review ? Quiet.amberInk : Quiet.muted;
    final e = item.entry;
    final about = [
      if (showDate) IstDay.of(e.at).shortDate,
      istTime(e.at),
      if (review) reviewDetail(item) else if (item.category != null) item.category!.label,
    ].join(' · ');
    final refund = item.state == EntryState.refunded;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: review ? Quiet.amber : Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(iconFor(item), color: ink, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.merchant,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink),
                        ),
                        Text(about, style: TextStyle(color: quiet)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${refund ? '+' : ''}${formatPaise(e.amountPaise)}',
                          style: amountStyle.copyWith(
                            fontSize: 16,
                            color: refund ? Quiet.teal : ink,
                          ),
                        ),
                        Text(
                          stateLabel(item),
                          textAlign: TextAlign.end,
                          style: TextStyle(color: quiet),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Confirms a change and offers to take it back.
void showUndo(BuildContext context, String message, Future<void> Function() undo) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        persist: false,
        duration: const Duration(seconds: 8),
        action: SnackBarAction(label: 'Undo', onPressed: undo),
      ),
    );
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));
}
