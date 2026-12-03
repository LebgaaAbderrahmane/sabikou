import 'habit.dart';

/// One person's result for one week in one group.
///
/// [max] is stored per member because it depends on their own join date and on
/// when habits were added or removed — two members of the same group can
/// legitimately have different maximums in the same week.
class WeekScore {
  const WeekScore({
    required this.total,
    required this.max,
    required this.perHabit,
  });

  final int total;
  final int max;

  /// habit key → completed days this week.
  final Map<String, int> perHabit;

  static const empty = WeekScore(total: 0, max: 0, perHabit: <String, int>{});

  double get ratio => max <= 0 ? 0 : (total / max).clamp(0.0, 1.0);

  Map<String, dynamic> toMap(String uid) => {
    'uid': uid,
    'total': total,
    'max': max,
    'perHabit': perHabit,
    'updatedAt': DateTime.now().toUtc().millisecondsSinceEpoch,
  };

  factory WeekScore.fromMap(Map<String, dynamic> map) {
    final raw = map['perHabit'];
    return WeekScore(
      total: (map['total'] as num?)?.toInt() ?? 0,
      max: (map['max'] as num?)?.toInt() ?? 0,
      perHabit: {
        if (raw is Map)
          for (final entry in raw.entries)
            entry.key.toString(): (entry.value as num?)?.toInt() ?? 0,
      },
    );
  }
}

/// The whole scoring model, as one pure function.
///
/// Kept free of Firebase, widgets and `DateTime.now()` so it can be tested
/// against the PRD's worked example and its edge cases.
///
/// The maximum always covers the full week: a daily habit is out of 7, a
/// Mondays-and-Thursdays habit is out of 2 — each multiplied by the habit's
/// weight. Only the *score* starts at the join date, so someone who joins on
/// Thursday cannot backfill the week, but the denominator still says what the
/// week was worth.
WeekScore computeWeekScore({
  required Iterable<HabitConfig> habits,
  required Map<int, Set<String>> checkinsByDay,
  required int weekStart,
  int? joinedDay,
}) {
  final last = weekStart + 6;
  final scoreFrom = (joinedDay != null && joinedDay > weekStart)
      ? joinedDay
      : weekStart;

  var total = 0;
  var max = 0;
  final perHabit = <String, int>{};

  for (final habit in habits) {
    final weight = habit.weight < 1 ? 1 : habit.weight;
    if (habit.frequency == HabitFrequency.weekly) {
      // A weekly habit is worth one point for the whole week, and only counts
      // if it was available for at least one day inside the window.
      var eligible = false;
      for (var day = weekStart; day <= last; day++) {
        if (habit.activeOn(day)) {
          eligible = true;
          break;
        }
      }
      if (!eligible) continue;
      max += weight;
      for (var day = scoreFrom; day <= last; day++) {
        if (checkinsByDay[day]?.contains(habit.key) ?? false) {
          total += weight;
          perHabit[habit.key] = weight;
          break;
        }
      }
      continue;
    }

    var completed = 0;
    for (var day = weekStart; day <= last; day++) {
      if (!habit.activeOn(day)) continue;
      max += weight;
      if (day < scoreFrom) continue;
      if (checkinsByDay[day]?.contains(habit.key) ?? false) completed++;
    }
    if (completed > 0) perHabit[habit.key] = completed * weight;
    total += completed * weight;
  }

  return WeekScore(total: total, max: max, perHabit: perHabit);
}

/// Habit keys that count on [day], across every group the person belongs to.
/// Used by the Today screen after its habits have been merged and deduplicated.
Set<String> activeKeysOn(int day, Iterable<HabitConfig> habits) {
  return <String>{
    for (final habit in habits)
      if (habit.activeOn(day)) habit.key,
  };
}

/// Merge the same habit key coming from several groups.
///
/// Group-specific edits (a rename, a different frequency) genuinely differ, so
/// a key can be active in one group and not another on the same day. The merged
/// view keeps the first configuration for display and lets the chip list show
/// which groups actually count it today.
class MergedHabit {
  const MergedHabit({
    required this.habit,
    required this.groupIds,
    required this.activeGroupIds,
  });

  final HabitConfig habit;

  /// Groups that track this habit at all.
  final List<String> groupIds;

  /// Groups where it counts *today*.
  final List<String> activeGroupIds;

  bool get countsToday => activeGroupIds.isNotEmpty;
}

List<MergedHabit> mergeHabits({
  required Map<String, List<HabitConfig>> habitsByGroup,
  required int day,
}) {
  final byKey = <String, List<({String groupId, HabitConfig habit})>>{};
  habitsByGroup.forEach((groupId, habits) {
    for (final habit in habits) {
      if (habit.isRetired) continue;
      byKey.putIfAbsent(habit.key, () => []).add((
        groupId: groupId,
        habit: habit,
      ));
    }
  });

  final merged = <MergedHabit>[];
  byKey.forEach((key, entries) {
    final active = entries.where((e) => e.habit.activeOn(day)).toList();
    if (active.isEmpty) return;
    merged.add(
      MergedHabit(
        habit: active.first.habit,
        groupIds: entries.map((e) => e.groupId).toList(),
        activeGroupIds: active.map((e) => e.groupId).toList(),
      ),
    );
  });

  merged.sort((a, b) {
    final slotA = a.habit.slot.index;
    final slotB = b.habit.slot.index;
    if (slotA != slotB) return slotA.compareTo(slotB);
    if (a.habit.order != b.habit.order) {
      return a.habit.order.compareTo(b.habit.order);
    }
    return a.habit.nameAr.compareTo(b.habit.nameAr);
  });
  return merged;
}
