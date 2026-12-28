import 'calendar.dart';
import 'entry.dart';
import 'ledger.dart';
import 'savings.dart';

/// How many seven-day weeks a habit is looked for in, and a plan is compared with.
const weeksCompared = 4;

/// Weeks with anything recorded that are needed before anything is suggested or compared.
const fewestWeeks = 3;

/// Times a habit has to have happened in those weeks.
const _fewestTimes = 4;

/// A habit whose change would have come to less than this in all the weeks isn't worth a card.
const _smallPaise = 20000;

/// A ledger with this share of its spending unsorted gets asked to sort some first.
const _unsortedShare = 4;

/// A purchase costing more than this many times the place's usual one is treated as a one-off.
const _farAboveUsual = 3;

/// The most ideas shown at once.
const _mostIdeas = 3;

/// Spending that ideas can be about.
const suggested = flexibleCategories;

/// Spending that ideas can be about once the person turns it on.
const optional = {Category.travel, Category.groceries};

/// The middle one, or the lower of the two in the middle.
int lowerMiddle(List<int> values) => ([...values]..sort())[(values.length - 1) ~/ 2];

/// Some spending after refunds, and the purchases it is made of.
typedef Spending = ({int paise, List<String> ids});

/// A purchase that still costs something after refunds.
typedef Purchase = ({ResolvedEntry item, int paise});

/// Every such purchase up to [now], oldest first.
List<Purchase> purchasesUntil(Ledger ledger, DateTime now) {
  final refunded = refundedBy(ledger, now);
  return [
    for (final item in ledger.all)
      if (item.state == EntryState.counted && !item.entry.at.isAfter(now))
        if (item.contributionPaise - (refunded[item.entry.id] ?? 0) case final paise when paise > 0)
          (item: item, paise: paise),
  ];
}

/// The four blocks of seven days before [start], each with every weekday once.
class UsualWeeks {
  UsualWeeks.before(IstDay start) : first = start.addDays(-7 * weeksCompared);
  const UsualWeeks.from(this.first);

  final IstDay first;

  /// The day after the last week.
  IstDay get after => first.addDays(7 * weeksCompared);
  IstDay startOf(int week) => first.addDays(7 * week);

  /// The week [at] is in, or null if it is in none.
  int? indexOf(DateTime at) {
    if (at.isBefore(first.start) || !at.isBefore(after.start)) return null;
    return at.difference(first.start).inDays ~/ 7;
  }

  /// The weeks with anything recorded. Without any, a week is missing and not a week of ₹0.
  Set<int> usableIn(Ledger ledger) => {
    for (final r in ledger.all)
      if (r.state != EntryState.failed) ?indexOf(r.entry.at),
  };
}

/// What a habit came to in one week. [times] are its costs, one for each day at each place.
class HabitWeek {
  const HabitWeek({required this.start, required this.usable, required this.times});
  final IstDay start;

  /// False if nothing at all was recorded that week.
  final bool usable;
  final List<int> times;
  int get paise => times.fold(0, (sum, paise) => sum + paise);
}

/// Something bought again and again, at one place or at several of one kind.
class Habit {
  Habit._({
    required this.place,
    required this.places,
    required this.category,
    required this.weeks,
    required this.ids,
    required this.weekendTimes,
    required this.notAt,
    required this.kinds,
  });

  /// Groups [purchases] by day and place. They have to be in [usual].
  factory Habit._of(
    List<Purchase> purchases,
    UsualWeeks usual,
    Set<int> usable, {
    required String? place,
    required Set<Category> kinds,
    Set<String> notAt = const {},
  }) {
    final times = <(String, IstDay), int>{};
    final categories = <Category, int>{};
    for (final (:item, :paise) in purchases) {
      final e = item.entry;
      times.update((e.merchantKey, IstDay.of(e.at)), (v) => v + paise, ifAbsent: () => paise);
      categories.update(item.category!, (v) => v + paise, ifAbsent: () => paise);
    }
    final weeks = [for (var i = 0; i < weeksCompared; i++) <int>[]];
    for (final MapEntry(key: (_, day), value: paise) in times.entries) {
      weeks[usual.indexOf(day.noon)!].add(paise);
    }
    final most = categories.values.reduce((a, b) => a > b ? a : b);
    return Habit._(
      place: place,
      places: {for (final (place, _) in times.keys) place},
      category: categories.keys.firstWhere((c) => categories[c] == most),
      weeks: [
        for (final (i, times) in weeks.indexed)
          HabitWeek(start: usual.startOf(i), usable: usable.contains(i), times: times),
      ],
      ids: [for (final p in purchases) p.item.entry.id],
      weekendTimes: times.keys.where((t) => t.$2.weekday >= DateTime.friday).length,
      notAt: notAt,
      kinds: kinds,
    );
  }

  /// The place's name. Null if there are several.
  final String? place;

  /// See [Entry.merchantKey].
  final Set<String> places;

  /// If there are several, the places that were left out of them.
  final Set<String> notAt;

  /// What most of it was spent on.
  final Category category;

  /// The categories that were looked at. Anything else bought at the same place isn't part of it.
  final Set<Category> kinds;
  final List<HabitWeek> weeks;

  /// The purchases, oldest first.
  final List<String> ids;

  /// How many times were on a Friday, Saturday or Sunday.
  final int weekendTimes;

  /// The same habit without the weeks that weren't normal ones.
  Habit without(Set<int> skipped) => Habit._(
    place: place,
    places: places,
    category: category,
    weeks: [
      for (final (i, w) in weeks.indexed)
        HabitWeek(start: w.start, usable: w.usable && !skipped.contains(i), times: w.times),
    ],
    ids: ids,
    weekendTimes: weekendTimes,
    notAt: notAt,
    kinds: kinds,
  );

  Iterable<HabitWeek> get _usable => weeks.where((w) => w.usable);
  int get times => weeks.fold(0, (sum, w) => sum + w.times.length);
  int get paise => weeks.fold(0, (sum, w) => sum + w.paise);
  Spending get part => (paise: paise, ids: ids);

  /// How often it happens in a middle week.
  int get usual => lowerMiddle([for (final w in _usable) w.times.length]);

  /// What each usable week would have cost less with at most [aim] times. The cheapest times are
  /// the ones left out, so this can't promise more than the change would have come to.
  List<int> replay(int aim) => [
    for (final w in _usable)
      ([...w.times]..sort())
          .take(w.times.length > aim ? w.times.length - aim : 0)
          .fold(0, (sum, paise) => sum + paise),
  ];

  /// The lowest and the middle of [replay], rounded down to ₹10.
  ({int low, int middle}) range(int aim) {
    final all = replay(aim);
    int tens(int paise) => paise ~/ 1000 * 1000;
    return (low: tens(all.reduce((a, b) => a < b ? a : b)), middle: tens(lowerMiddle(all)));
  }

  int get _worth => replay(usual - 1).fold(0, (sum, paise) => sum + paise);

  /// Often enough, in enough weeks, and with a time to spare each week.
  bool get _isHabit =>
      times >= _fewestTimes &&
      weeks.where((w) => w.times.isNotEmpty).length >= fewestWeeks &&
      usual >= 2;

  bool get _isSmall => _worth < _smallPaise || range(usual - 1).middle == 0;
}

/// A habit worth a look. [checkFirst] is the ID of something in Review that could change it, and
/// until that is settled no amount can be relied on.
typedef Idea = ({Habit habit, String? checkFirst});

/// What the four weeks before today say about spending less. Every rupee spent in them is in
/// exactly one of [ideas], [more], [small], [essentials], [oneOffs], [leftAlone], [unsorted] and
/// [rare].
class Opportunities {
  Opportunities._({
    required this.from,
    required this.to,
    required this.usableWeeks,
    required this.ideas,
    required this.more,
    required this.small,
    required this.essentials,
    required this.oneOffs,
    required this.leftAlone,
    required this.unsorted,
    required this.unsortedPlaces,
    required this.sortNext,
    required this.sortFirst,
    required this.rare,
    required this.waiting,
  });

  /// [leaveAlone] and [keepPlaces] are what the person doesn't want ideas about. [alsoIn] are
  /// the [optional] categories they turned on.
  factory Opportunities.of(
    Ledger ledger, {
    required DateTime now,
    Set<Category> leaveAlone = const {},
    Set<Category> alsoIn = const {},
    Set<String> keepPlaces = const {},
  }) {
    final weeks = UsualWeeks.before(IstDay.of(now));
    final usable = weeks.usableIn(ledger);
    final open = {...suggested, ...alsoIn.intersection(optional)}..removeAll(leaveAlone);
    final kept = {for (final name in keepPlaces) merchantKeyOf(name)};
    final unnamed = merchantKeyOf(unknownPayee);

    final essentials = <Purchase>[];
    final oneOffs = <Purchase>[];
    final leftAlone = <Purchase>[];
    final unsorted = <Purchase>[];
    final rare = <Purchase>[];
    final places = <String, List<Purchase>>{};
    for (final p in purchasesUntil(ledger, now)) {
      final e = p.item.entry;
      if (weeks.indexOf(e.at) == null) continue;
      final category = p.item.category!;
      if (category == Category.uncategorised) {
        unsorted.add(p);
      } else if (leaveAlone.contains(category) || kept.contains(e.merchantKey)) {
        leftAlone.add(p);
      } else if (!open.contains(category)) {
        essentials.add(p);
      } else if (p.item.oneOff) {
        oneOffs.add(p);
      } else if (e.merchantKey == unnamed) {
        rare.add(p);
      } else {
        (places[e.merchantKey] ??= []).add(p);
      }
    }

    final habits = <Habit>[];
    final others = <Category, List<Purchase>>{};
    for (final all in places.values) {
      final usual = lowerMiddle([for (final p in all) p.paise]);
      bool isFar(Purchase p) =>
          p.item.entry.userOneOff != false && p.paise > usual * _farAboveUsual;
      oneOffs.addAll(all.where(isFar));
      final here = all.where((p) => !isFar(p)).toList();
      final habit = Habit._of(
        here,
        weeks,
        usable,
        place: here.last.item.entry.merchant,
        kinds: open,
      );
      if (usable.length >= fewestWeeks && habit._isHabit) {
        habits.add(habit);
      } else {
        for (final p in here) {
          (others[p.item.category!] ??= []).add(p);
        }
      }
    }
    final own = {for (final h in habits) ...h.places, ...kept};
    for (final MapEntry(key: category, value: left) in others.entries) {
      left.sort((a, b) => a.item.entry.at.compareTo(b.item.entry.at));
      final habit = Habit._of(left, weeks, usable, place: null, kinds: {category}, notAt: own);
      if (usable.length >= fewestWeeks && habit.places.length > 1 && habit._isHabit) {
        habits.add(habit);
      } else {
        rare.addAll(left);
      }
    }
    habits.sort((a, b) {
      final byWorth = b._worth.compareTo(a._worth);
      return byWorth != 0 ? byWorth : b.paise.compareTo(a.paise);
    });

    final questions = _Questions.of(ledger, weeks);
    final worth = habits.where((h) => !h._isSmall).toList();
    final spent = [
      for (final part in [essentials, oneOffs, leftAlone, unsorted, rare])
        for (final p in part) p.paise,
      for (final h in habits) h.paise,
    ].fold(0, (sum, paise) => sum + paise);
    final byPlace = <String, int>{};
    for (final p in unsorted) {
      byPlace.update(p.item.entry.merchantKey, (v) => v + p.paise, ifAbsent: () => p.paise);
    }
    final largest = byPlace.keys.toList()..sort((a, b) => byPlace[b]!.compareTo(byPlace[a]!));
    final next = largest.take(3).toSet();
    return Opportunities._(
      from: weeks.first,
      to: weeks.after.addDays(-1),
      usableWeeks: usable.length,
      ideas: [for (final h in worth.take(_mostIdeas)) (habit: h, checkFirst: questions.about(h))],
      more: worth.skip(_mostIdeas).toList(),
      small: habits.where((h) => h._isSmall).toList(),
      essentials: _sum(essentials),
      oneOffs: _sum(oneOffs),
      leftAlone: _sum(leftAlone),
      unsorted: _sum(unsorted),
      unsortedPlaces: byPlace.length,
      sortNext: [
        for (final p in unsorted)
          if (next.contains(p.item.entry.merchantKey)) p.item.entry.id,
      ],
      sortFirst: unsorted.isNotEmpty && _sum(unsorted).paise * _unsortedShare >= spent,
      rare: _sum(rare),
      waiting: questions.uncounted,
    );
  }

  static Spending _sum(List<Purchase> all) =>
      (paise: all.fold(0, (sum, p) => sum + p.paise), ids: [for (final p in all) p.item.entry.id]);

  /// The first and last day looked at.
  final IstDay from;
  final IstDay to;

  /// Weeks with anything recorded, of [weeksCompared]. Below [fewestWeeks] there are no [ideas].
  final int usableWeeks;

  /// At most three, the one worth most first.
  final List<Idea> ideas;

  /// Habits after the first three.
  final List<Habit> more;

  /// Habits that would come to very little.
  final List<Habit> small;

  /// Bills, health, study, other, and what is only looked at when the person turns it on.
  final Spending essentials;
  final Spending oneOffs;
  final Spending leftAlone;
  final Spending unsorted;
  final int unsortedPlaces;

  /// The payments to sort first, from the three places with the most.
  final List<String> sortNext;

  /// Whether so much is unsorted that the rest says little.
  final bool sortFirst;

  /// Bought too seldom to call a habit, or from a payee without a name.
  final Spending rare;

  /// IDs of payments in Review from these weeks that aren't counted, and don't belong to an idea.
  final List<String> waiting;
}

/// What is waiting in Review and could change what a habit cost.
class _Questions {
  _Questions._(this.uncounted, this._orders, this._places);

  factory _Questions.of(Ledger ledger, UsualWeeks weeks) {
    final uncounted = <String>[];
    final orders = <String, Set<String>>{};
    final places = <String, Set<String>>{};
    for (final r in ledger.all) {
      if (r.state != EntryState.held) continue;
      final e = r.entry;
      if (r.review == ReviewReason.possibleDuplicate) {
        orders[e.id] = {r.relatedId!};
        if (weeks.indexOf(e.at) != null) places[e.id] = {e.merchantKey};
      } else if (directionOf(e) == PaymentDirection.incoming) {
        final likely = {for (final order in ledger.likelyOrdersFor(e.id)) order.entry.id};
        orders[e.id] = likely;
        // There is nothing it could change here, but it isn't counted either.
        if (likely.isEmpty &&
            r.review == ReviewReason.unmatchedRefund &&
            weeks.indexOf(e.at) != null) {
          uncounted.add(e.id);
        }
      } else if (weeks.indexOf(e.at) != null) {
        uncounted.add(e.id);
      }
    }
    return _Questions._(uncounted, orders, places);
  }

  final List<String> uncounted;
  final Map<String, Set<String>> _orders;
  final Map<String, Set<String>> _places;

  String? about(Habit habit) {
    final ids = habit.ids.toSet();
    for (final MapEntry(key: id, value: orders) in _orders.entries) {
      if (orders.any(ids.contains) || (_places[id]?.any(habit.places.contains) ?? false)) return id;
    }
    return null;
  }
}
