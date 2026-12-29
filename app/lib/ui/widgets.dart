import 'package:material_ui/material_ui.dart';

import '../domain/calendar.dart';
import '../domain/entry.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/setup.dart';
import '../app/ledger_controller.dart';
import 'strings.dart';
import 'theme.dart';

class Speech extends StatelessWidget {
  const Speech(this.strings, {required this.child, super.key});
  final Strings strings;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Semantics(localeForSubtree: Locale(strings.language.code), child: child);
}

/// Puts Flutter's own words, such as the calendar's and "Back", in the app's language. For a
/// [MaterialApp.builder], so dialogs get them too.
class FlutterWords extends StatelessWidget {
  const FlutterWords(this.controller, {required this.child, super.key});
  final LedgerController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, child) => Localizations.override(
      context: context,
      // India's English, or a typed 05/12 would be 12 May.
      locale: switch (controller.data.language) {
        AppLanguage.english => const Locale('en', 'IN'),
        final language => Locale(language.code),
      },
      delegates: GlobalMaterialLocalizations.delegates,
      child: child,
    ),
    child: child,
  );
}

/// The margin that keeps content readable on tablets and in a browser window.
double sideMargin(double width) => width > 600 ? (width - 560) / 2 : (width < 360 ? 16 : 20);

class ScreenBody extends StatelessWidget {
  const ScreenBody({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = sideMargin(box.maxWidth);
      return ListView(padding: EdgeInsets.fromLTRB(side, 12, side, 32), children: children);
    },
  );
}

/// A page whose main action stays in view while the rest scrolls.
class ActionPage extends StatelessWidget {
  const ActionPage({required this.children, required this.action, super.key});
  final List<Widget> children;
  final List<Widget> action;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxHeight < 520 || MediaQuery.textScalerOf(context).scale(16) > 22) {
        return ScreenBody(children: [...children, ...action]);
      }
      final side = sideMargin(box.maxWidth);
      return Column(
        children: [
          Expanded(child: ScreenBody(children: children)),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight * .45),
            child: SingleChildScrollView(
              primary: false,
              padding: EdgeInsets.fromLTRB(side, 10, side, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: action,
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// An icon on a soft square, to mark what a card or point is about.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(color: Quiet.mint, borderRadius: BorderRadius.circular(12)),
    child: Icon(icon, color: Quiet.forest, size: 22),
  );
}

/// Saves one change at a time and remembers whether the last one failed.
mixin SavesChanges<T extends StatefulWidget> on State<T> {
  var saving = false;
  Widget guardSave(Widget child) => PopScope<Object?>(
    canPop: !saving,
    child: AbsorbPointer(
      absorbing: saving,
      child: ExcludeFocus(excluding: saving, child: child),
    ),
  );
  var saveFailed = false;

  /// True if the change was stored and this widget is still on screen.
  Future<bool> store(Future<void> Function() change) async {
    if (!mounted || saving) return false;
    final route = ModalRoute.of(context);
    if (route?.isCurrent == false) return false;
    setState(() {
      saving = true;
      saveFailed = false;
    });
    var stored = true;
    try {
      await change();
    } on Object {
      stored = false;
    }
    if (!mounted) return false;
    setState(() {
      saving = false;
      saveFailed = !stored;
    });
    return stored && route?.isCurrent != false;
  }
}

class SaveFailed extends StatelessWidget {
  const SaveFailed(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: const TextStyle(color: Quiet.red, fontWeight: FontWeight.w600),
      ),
    ),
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

/// Has a screen reader read [child] line by line. Otherwise it reads all plain text in a list item
/// at once, before the headings and buttons in between.
class ReadInOrder extends StatelessWidget {
  const ReadInOrder({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, explicitChildNodes: true, child: child);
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
String stateLabel(ResolvedEntry r, Strings s) => switch (r.state) {
  _ when r.review != null => s.review,
  EntryState.counted => s.recorded,
  EntryState.refunded => s.refundType,
  EntryState.held => s.review,
  EntryState.merged => s.samePayment,
  EntryState.duplicate => s.duplicate,
  EntryState.pending => s.pending,
  EntryState.failed => s.failed,
  EntryState.notSpending => s.notSpent,
};

String reviewDetail(ResolvedEntry r, Strings s) => switch (r.review) {
  ReviewReason.uncategorised => s.needsCategory,
  ReviewReason.possibleDuplicate => s.maybeDuplicate,
  ReviewReason.unclearType => s.unclearType,
  ReviewReason.unclearStatus => s.maybeFailed,
  ReviewReason.unmatchedRefund => s.refundAlone,
  ReviewReason.conflictingDetails => s.conflictSummary,
  ReviewReason.shakyReading => s.shakySummary,
  null => '',
};

String? transactionType(ResolvedEntry item, Strings s) {
  final e = item.entry;
  if (item.review == ReviewReason.conflictingDetails ||
      item.state == EntryState.failed ||
      item.state == EntryState.pending) {
    return null;
  }
  if (item.review == ReviewReason.unclearType) {
    return !e.conflicting && e.direction == PaymentDirection.outgoing ? s.outgoing : null;
  }
  if (item.state == EntryState.counted) return s.purchase;
  return switch (item.nonSpendingKind ?? e.userKind ?? e.kind) {
    EntryKind.income => s.receivedMoney,
    EntryKind.transfer => s.transferMoney,
    EntryKind.expense => s.purchase,
    EntryKind.refund => s.refundType,
    _ => null,
  };
}

class EntryRow extends StatelessWidget {
  const EntryRow({
    required this.strings,
    required this.item,
    required this.onTap,
    this.showDate = false,
    super.key,
  });
  final Strings strings;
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
      if (showDate) strings.shortDate(IstDay.of(e.at)),
      if (e.timeKnown) istTime(e.at),
      if (e.source == EntrySource.alert) ?transactionType(item, strings),
      if (review)
        reviewDetail(item, strings)
      else if (item.category != null)
        strings.categoryName(item.category!),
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
                          e.merchant == unknownPayee ? strings.partyUnknown : e.merchant,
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
                          stateLabel(item, strings),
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

/// Marks a page nothing is typed on, so a tap on a widget may close it.
const readOnlyPage = RouteSettings(name: 'read-only');

/// Closes the pages marked [readOnlyPage], down to the first that isn't one.
void leaveReadOnlyPages(BuildContext context) =>
    Navigator.of(context)
        .popUntil((route) => route.isFirst || route.settings.name != readOnlyPage.name);

/// Opens [page] without a message from before over its buttons.
Future<void> openClear(BuildContext context, Widget page, {RouteSettings? settings}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(settings: settings, builder: (_) => page));
}

/// Confirms a change and offers to take it back.
void showUndo(BuildContext context, String message, LedgerController controller) {
  final messenger = ScaffoldMessenger.of(context);
  final s = Strings.of(controller.data.language);
  final undo = controller.undo;
  final session = controller.generation;
  bool active() => messenger.mounted && !controller.erasing && session == controller.generation;

  void offer(String text, String label) {
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Speech(s, child: Text(text)),
          persist: false,
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: label,
            onPressed: () async {
              if (!active()) return;
              try {
                await undo();
              } on Object {
                if (active()) offer(s.saveFailed, s.retry);
              }
            },
          ),
        ),
      );
  }

  if (active()) offer(message, s.undo);
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));
}
