/// The point value a group admin can give a habit, a challenge or a material.
///
/// Kept small on purpose: a weight is a nudge, not a second scoring system.
/// The weekly maximum grows with it, so a heavier habit is worth more without
/// making the leaderboard incomparable between weeks.
const int minWeight = 1;
const int maxWeight = 10;

int clampWeight(Object? raw) {
  final value = raw is num ? raw.toInt() : minWeight;
  if (value < minWeight) return minWeight;
  if (value > maxWeight) return maxWeight;
  return value;
}
