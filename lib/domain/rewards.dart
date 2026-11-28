/// Rewards, kept pure: every number here is derived from the person's own
/// check-ins, so two devices compute the same level and the same badges without
/// a server.
class RewardStats {
  const RewardStats({
    this.totalPoints = 0,
    this.daysTouched = 0,
    this.bestStreak = 0,
    this.currentStreak = 0,
  });

  /// One point per completed habit-day, the same unit the weekly board uses.
  final int totalPoints;

  /// Days with at least one check-in.
  final int daysTouched;

  /// Longest run of consecutive days, ever.
  final int bestStreak;

  /// The run that is still alive: consecutive days ending today, or yesterday
  /// when today has not been logged yet.
  final int currentStreak;

  static const empty = RewardStats();
}

/// Lifetime totals from the day documents. [days] maps a day number to the
/// habit keys completed on it.
RewardStats computeRewardStats(
  Map<int, Set<String>> days, {
  required int today,
}) {
  if (days.isEmpty) return RewardStats.empty;

  var total = 0;
  for (final keys in days.values) {
    total += keys.length;
  }

  final ordered = days.keys.toList()..sort();
  var best = 0;
  var run = 0;
  int? previous;
  for (final day in ordered) {
    run = (previous != null && day == previous + 1) ? run + 1 : 1;
    if (run > best) best = run;
    previous = day;
  }

  var current = 0;
  var cursor = days.containsKey(today) ? today : today - 1;
  while (days.containsKey(cursor)) {
    current++;
    cursor--;
  }

  return RewardStats(
    totalPoints: total,
    daysTouched: ordered.length,
    bestStreak: best,
    currentStreak: current,
  );
}

/// Levels widen as they go: the first step after a good week, the last after
/// a season of them.
class RewardLevel {
  const RewardLevel(this.title, this.threshold);

  final String title;
  final int threshold;
}

const rewardLevels = <RewardLevel>[
  RewardLevel('بداية', 0),
  RewardLevel('مواظب', 100),
  RewardLevel('مثابر', 250),
  RewardLevel('ثابت', 500),
  RewardLevel('راسخ', 900),
  RewardLevel('سبّاق', 1400),
  RewardLevel('متقن', 2000),
  RewardLevel('رائد', 2800),
  RewardLevel('قمة', 4000),
];

/// 0-based; display `level + 1`.
int levelFor(int totalPoints) {
  var level = 0;
  for (var i = 0; i < rewardLevels.length; i++) {
    if (totalPoints >= rewardLevels[i].threshold) level = i;
  }
  return level;
}

/// Points still needed for the next level, or null at the top.
int? pointsToNextLevel(int totalPoints) {
  final level = levelFor(totalPoints);
  if (level >= rewardLevels.length - 1) return null;
  return rewardLevels[level + 1].threshold - totalPoints;
}

/// Where the person sits between this level and the next, 0..1.
double levelProgress(int totalPoints) {
  final level = levelFor(totalPoints);
  if (level >= rewardLevels.length - 1) return 1;
  final from = rewardLevels[level].threshold;
  final to = rewardLevels[level + 1].threshold;
  if (to <= from) return 1;
  return ((totalPoints - from) / (to - from)).clamp(0.0, 1.0);
}

/// Permanent achievements. Ids are stored on the profile; the copy and the
/// icons live in the UI so this file stays free of Flutter.
const rewardBadgeIds = <String>[
  'first',
  'days10',
  'days50',
  'days100',
  'streak7',
  'streak30',
  'points100',
  'points500',
  'points1000',
];

bool hasBadge(String id, RewardStats stats) {
  return switch (id) {
    'first' => stats.daysTouched >= 1,
    'days10' => stats.daysTouched >= 10,
    'days50' => stats.daysTouched >= 50,
    'days100' => stats.daysTouched >= 100,
    'streak7' => stats.bestStreak >= 7,
    'streak30' => stats.bestStreak >= 30,
    'points100' => stats.totalPoints >= 100,
    'points500' => stats.totalPoints >= 500,
    'points1000' => stats.totalPoints >= 1000,
    _ => false,
  };
}

/// Everything earned so far, in the canonical order.
List<String> earnedBadges(RewardStats stats) => [
  for (final id in rewardBadgeIds)
    if (hasBadge(id, stats)) id,
];
