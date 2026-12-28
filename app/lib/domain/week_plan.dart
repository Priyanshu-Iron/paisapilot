import 'calendar.dart';
import 'entry.dart';
import 'ledger.dart';
import 'opportunities.dart';

/// How long after the compared weeks a plan can still be set beside them. Four plans in a row fit.
/// Comparing with newer weeks would make a good week part of the usual, where it hides itself.
const _comparableDays = 7 * weeksCompared;

const _planDays = 7;

final _unnamed = merchantKeyOf(unknownPayee);

/// What the person says about the week, once it is over.
enum WeekAnswer { normal, missing, unusual }

/// One change for seven days: do this at most [aim] times.
///
/// It keeps no amount. What it was compared with and how it went are worked out from the ledger
/// every time, so a late refund or a correction changes them.
class WeekPlan {
  const WeekPlan._({
    required this.place,
    required this.keys,
    required this.notAt,
    required this.category,
    required this.kinds,
    required this.start,
    required this.weeks,
    required this.compared,
    required this.aim,
    required this.usual,
    this.answer,
  });

  factory WeekPlan.of(Habit habit, Ledger ledger, {required IstDay start, required int aim}) {
    if (aim < 1 || aim >= habit.usual) throw ArgumentError.value(aim, 'aim');
    // New payments arrive with the recorded name, whatever the person calls the place.
    final own = {...habit.places, for (final id in habit.ids) ?ledger[id]?.entry.recordedKey}
      ..remove(_unnamed);
    final notAt = {
      ...habit.notAt,
      for (final ResolvedEntry(entry: e) in ledger.all)
        if (habit.place == null) ...[
          if (habit.notAt.contains(e.merchantKey)) e.recordedKey,
        ] else if (own.contains(e.recordedKey))
          // Another place that is recorded under the same name.
          e.merchantKey,
    };
    return WeekPlan._(
      place: habit.place,
      keys: habit.place == null ? const {} : own,
      notAt: notAt.difference(own),
      category: habit.category,
      kinds: habit.kinds,
      start: start,
      weeks: UsualWeeks.before(start),
      compared: {
        for (final (i, week) in habit.weeks.indexed)
          if (week.usable) i,
      },
      aim: aim,
      usual: habit.usual,
    );
  }

  /// Null if any part can't be read.
  static WeekPlan? tryParse(Object? json) {
    if (json case {
      'category': final String category,
      'start': final String start,
      'weeks_from': final String from,
      'compared': final List<dynamic> compared,
      'aim': final int aim,
      'usual': final int usual,
    }) {
      final kind = Category.values.asNameMap()[category];
      final (first, weeks) = (IstDay.tryParse(start), IstDay.tryParse(from));
      final place = json['place'];
      if (kind == null || first == null || weeks == null || aim < 1 || aim >= usual) return null;
      if (compared.any((week) => week is! int || week < 0 || week >= weeksCompared)) return null;
      if (place is! String?) return null;
      final plan = WeekPlan._(
        place: place,
        keys: _names(json['places']),
        notAt: _names(json['not_at']),
        category: kind,
        kinds: {kind, for (final name in _names(json['kinds'])) ?Category.values.asNameMap()[name]},
        start: first,
        weeks: UsualWeeks.from(weeks),
        compared: compared.cast<int>().toSet(),
        aim: aim,
        usual: usual,
        answer: WeekAnswer.values.asNameMap()[json['answer']],
      );
      if (plan._isComparableFrom(first) && (place == null || plan.keys.isNotEmpty)) return plan;
    }
    return null;
  }

  static Set<String> _names(Object? json) => {
    if (json is List<dynamic>)
      for (final name in json)
        if (name is String) name,
  };

  /// The place's name. Null for a category at several places.
  final String? place;

  /// Every form of the place's name. Empty if there are several.
  final Set<String> keys;

  /// Places this isn't about: others that are recorded under a name in [keys] or, if there are
  /// several, the ones in [category] with a habit of their own or left alone.
  final Set<String> notAt;
  final Category category;

  /// The categories it is about at [place]. The groceries of a shop don't belong to its orders.
  final Set<Category> kinds;
  final IstDay start;
  final UsualWeeks weeks;

  /// Which of [weeks] were normal ones.
  final Set<int> compared;
  final int aim;
  final int usual;
  final WeekAnswer? answer;

  /// The day after the last.
  IstDay get after => start.addDays(_planDays);
  IstDay get last => after.addDays(-1);
  bool hasEnded(DateTime now) => !now.isBefore(after.start);

  bool _isComparableFrom(IstDay day) =>
      day.compareTo(weeks.after) >= 0 && day.compareTo(weeks.after.addDays(_comparableDays)) < 0;

  bool includes(ResolvedEntry item) {
    final e = item.entry;
    if (notAt.contains(e.merchantKey)) return false;
    // A payment without a category may well belong to the one place. It can't belong to several.
    return place == null
        ? item.category == category &&
              !item.oneOff &&
              e.merchantKey != _unnamed &&
              !notAt.contains(e.recordedKey)
        : (keys.contains(e.merchantKey) || keys.contains(e.recordedKey)) &&
              (item.category == Category.uncategorised || kinds.contains(item.category));
  }

  WeekPlan aiming(int aim) => _with(aim: aim);
  WeekPlan comparing(Set<int> weeks) => _with(compared: weeks);
  WeekPlan answered(WeekAnswer? answer) => _with(answer: answer);

  /// The same change for the week from [day], beside the same earlier weeks. Null once those are
  /// too old.
  WeekPlan? again(IstDay day) => _isComparableFrom(day) ? _with(start: day) : null;

  WeekPlan _with({IstDay? start, Set<int>? compared, int? aim, WeekAnswer? answer}) => WeekPlan._(
    place: place,
    keys: keys,
    notAt: notAt,
    category: category,
    kinds: kinds,
    start: start ?? this.start,
    weeks: weeks,
    compared: compared ?? this.compared,
    aim: aim ?? this.aim,
    usual: usual,
    answer: answer,
  );

  Map<String, dynamic> toJson() => {
    'place': ?place,
    if (keys.isNotEmpty) 'places': keys.toList(),
    if (notAt.isNotEmpty) 'not_at': notAt.toList(),
    'category': category.name,
    'kinds': [for (final kind in kinds) kind.name],
    'start': '$start',
    'weeks_from': '${weeks.first}',
    'compared': compared.toList()..sort(),
    'aim': aim,
    'usual': usual,
    'answer': ?answer?.name,
  };
}

/// What was spent in one week, and on how many days at how many places.
typedef WeekSpending = ({IstDay start, int times, int paise, List<String> ids});

/// What can be said about a plan's week.
sealed class WeekOutcome {
  const WeekOutcome();
}

class Running extends WeekOutcome {
  const Running();
}

/// The week is over and the person hasn't said whether it was a normal one.
class Unanswered extends WeekOutcome {
  const Unanswered();
}

enum WhyNot {
  /// The person said it wasn't a normal week, or that something is missing.
  answer,

  /// Nothing at all was recorded that week.
  nothing,

  /// Fewer than [fewestWeeks] weeks to compare with.
  weeks,

  /// Something in Review, or still pending, belongs to one of the weeks.
  waiting,

  /// What has no category that week is as much as the drop, so it may have moved there.
  unsorted,
}

class NotCompared extends WeekOutcome {
  const NotCompared(this.why, [this.ids = const []]);
  final WhyNot why;

  /// The payments to look at first.
  final List<String> ids;
}

/// Below every week it was compared with. It can't show why.
class Less extends WeekOutcome {
  const Less({required this.placePaise, required this.categoryPaise});

  /// How far below the lowest week the plan's own spending was, and its whole category.
  final int placePaise;
  final int categoryPaise;

  /// The smaller, so that spending that moved next door isn't counted.
  int get paise => placePaise < categoryPaise ? placePaise : categoryPaise;
}

/// The place was below every week, but its category wasn't.
class OnlyMoved extends WeekOutcome {
  const OnlyMoved(this.placePaise);
  final int placePaise;
}

class Within extends WeekOutcome {
  const Within();
}

/// Above every week it was compared with.
class More extends WeekOutcome {
  const More(this.paise);
  final int paise;
}

/// A plan set beside the ledger.
class WeekCheck {
  const WeekCheck._({
    required this.plan,
    required this.day,
    required this.week,
    required this.before,
    required this.outcome,
  });

  factory WeekCheck.of(WeekPlan plan, Ledger ledger, {required DateTime now}) {
    // A one-off the app only guessed at still counts here. Leaving it out would make a costly
    // week look like a cheap one.
    final purchases = [
      for (final p in purchasesUntil(ledger, now))
        if (p.item.entry.userOneOff != true) p,
    ];
    WeekSpending spent(IstDay start, bool Function(ResolvedEntry) counts) {
      final times = <(String, IstDay)>{};
      final ids = <String>[];
      var sum = 0;
      for (final (:item, :paise) in purchases) {
        final e = item.entry;
        if (e.at.isBefore(start.start) || !e.at.isBefore(start.addDays(_planDays).start)) continue;
        if (!counts(item)) continue;
        // Its forms are one place.
        times.add((plan.place ?? e.merchantKey, IstDay.of(e.at)));
        ids.add(e.id);
        sum += paise;
      }
      return (start: start, times: times.length, paise: sum, ids: ids);
    }

    final usable = plan.weeks.usableIn(ledger).intersection(plan.compared).toList()..sort();
    final week = spent(plan.start, plan.includes);
    final before = [for (final i in usable) spent(plan.weeks.startOf(i), plan.includes)];

    WeekOutcome compare() {
      if (!plan.hasEnded(now)) return const Running();
      if (plan.answer == null) return const Unanswered();
      if (plan.answer != WeekAnswer.normal) return const NotCompared(WhyNot.answer);
      final waiting = _waiting(ledger, plan, usable);
      if (waiting.isNotEmpty) return NotCompared(WhyNot.waiting, waiting);
      if (!ledger.all.any((r) => r.state != EntryState.failed && _isIn(plan.start, r.entry.at))) {
        return const NotCompared(WhyNot.nothing);
      }
      if (before.length < fewestWeeks) return const NotCompared(WhyNot.weeks);

      final amounts = [for (final w in before) w.paise]..sort();
      final drop = amounts.first - week.paise;
      if (week.paise > amounts.last) return More(week.paise - amounts.last);
      if (drop <= 0) return const Within();
      final unsorted = spent(
        plan.start,
        (r) => r.category == Category.uncategorised && !plan.includes(r),
      );
      bool kind(ResolvedEntry r) => r.category == plan.category || plan.includes(r);
      final all = [for (final i in usable) spent(plan.weeks.startOf(i), kind).paise]..sort();
      final allDrop = all.first - spent(plan.start, kind).paise;
      if (allDrop <= 0) return OnlyMoved(drop);
      final less = Less(placePaise: drop, categoryPaise: allDrop);
      return unsorted.paise >= less.paise ? NotCompared(WhyNot.unsorted, unsorted.ids) : less;
    }

    return WeekCheck._(
      plan: plan,
      day: IstDay.of(now).start.difference(plan.start.start).inDays + 1,
      week: week,
      before: before,
      outcome: compare(),
    );
  }

  static bool _isIn(IstDay start, DateTime at) =>
      !at.isBefore(start.start) && at.isBefore(start.addDays(_planDays).start);

  /// What isn't counted yet and could change one of the weeks.
  static List<String> _waiting(Ledger ledger, WeekPlan plan, List<int> usable) {
    bool counts(DateTime at) =>
        _isIn(plan.start, at) || usable.any((i) => _isIn(plan.weeks.startOf(i), at));
    return [
      for (final r in ledger.all)
        if (r.state == EntryState.held &&
                (counts(r.entry.at) ||
                    ledger.likelyOrdersFor(r.entry.id).any((o) => counts(o.entry.at))) ||
            r.state == EntryState.pending && _isIn(plan.start, r.entry.at))
          r.entry.id,
    ];
  }

  final WeekPlan plan;

  /// 1 on the first day.
  final int day;
  final WeekSpending week;

  /// The weeks it is compared with, oldest first.
  final List<WeekSpending> before;
  final WeekOutcome outcome;
}
