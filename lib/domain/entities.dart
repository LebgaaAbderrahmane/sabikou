import '../core/dates.dart';
import 'habit.dart';
import 'scoring.dart';

/// The signed-in person's own record.
///
/// `joinedAt` maps a group id to the ISO date they joined, which is what lets
/// a late joiner's maximum be clamped without an extra read per group.
class UserProfile {
  const UserProfile({
    required this.uid,
    this.displayName = '',
    this.avatar = 0,
    this.avatarColor = 0,
    this.phone = '',
    this.remindersOn = false,
    this.reminderMinutes = 20 * 60,
    this.joinedAt = const <String, String>{},
    this.totalPoints = 0,
    this.daysTouched = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.statsDay = '',
    this.badges = const <String>[],
    this.rewardsDirty = false,
  });

  final String uid;
  final String displayName;
  final int avatar;

  /// A chosen background colour as a raw ARGB int. Zero means "use the preset
  /// indexed by [avatar]", so profiles written before the picker keep working.
  final int avatarColor;

  /// With country code, e.g. +213555123456. Optional; visible to the groups
  /// the person belongs to, and used for the qiyam call rotation.
  final String phone;
  final bool remindersOn;

  /// Minutes from local midnight.
  final int reminderMinutes;
  final Map<String, String> joinedAt;

  /// Lifetime totals, recomputed at most once a day from the day documents.
  final int totalPoints;
  final int daysTouched;
  final int currentStreak;
  final int bestStreak;

  /// The day these totals were last recomputed, ISO. Empty for a new profile.
  final String statsDay;

  /// Permanent achievement ids earned so far.
  final List<String> badges;

  /// A check-in happened after the last totals scan, so the badge view must
  /// refresh before it is shown. Avoids rescanning the day history on every
  /// single tick.
  final bool rewardsDirty;

  bool get hasName => displayName.trim().isNotEmpty;

  int? joinedDay(String groupId) => Dates.parseIso(joinedAt[groupId]);

  Map<String, dynamic> toMap() => {
    'displayName': displayName,
    'avatar': avatar,
    'avatarColor': avatarColor,
    'phone': phone,
    'remindersOn': remindersOn,
    'reminderMinutes': reminderMinutes,
    'joinedAt': joinedAt,
    'totalPoints': totalPoints,
    'daysTouched': daysTouched,
    'currentStreak': currentStreak,
    'bestStreak': bestStreak,
    'statsDay': statsDay,
    'badges': badges,
    'rewardsDirty': rewardsDirty,
    'createdAt': DateTime.now().toUtc().millisecondsSinceEpoch,
  };

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    final rawJoined = map['joinedAt'];
    final rawBadges = map['badges'];
    return UserProfile(
      uid: uid,
      displayName: map['displayName'] as String? ?? '',
      avatar: (map['avatar'] as num?)?.toInt() ?? 0,
      avatarColor: (map['avatarColor'] as num?)?.toInt() ?? 0,
      phone: map['phone'] as String? ?? '',
      remindersOn: map['remindersOn'] as bool? ?? false,
      reminderMinutes: (map['reminderMinutes'] as num?)?.toInt() ?? 20 * 60,
      joinedAt: {
        if (rawJoined is Map)
          for (final entry in rawJoined.entries)
            entry.key.toString(): entry.value.toString(),
      },
      totalPoints: (map['totalPoints'] as num?)?.toInt() ?? 0,
      daysTouched: (map['daysTouched'] as num?)?.toInt() ?? 0,
      currentStreak: (map['currentStreak'] as num?)?.toInt() ?? 0,
      bestStreak: (map['bestStreak'] as num?)?.toInt() ?? 0,
      statsDay: map['statsDay'] as String? ?? '',
      badges: [
        if (rawBadges is List)
          for (final id in rawBadges)
            if (id is String) id,
      ],
      rewardsDirty: map['rewardsDirty'] as bool? ?? false,
    );
  }

  UserProfile copyWith({
    String? displayName,
    int? avatar,
    int? avatarColor,
    String? phone,
    bool? remindersOn,
    int? reminderMinutes,
  }) {
    return UserProfile(
      uid: uid,
      displayName: displayName ?? this.displayName,
      avatar: avatar ?? this.avatar,
      avatarColor: avatarColor ?? this.avatarColor,
      phone: phone ?? this.phone,
      remindersOn: remindersOn ?? this.remindersOn,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      joinedAt: joinedAt,
      totalPoints: totalPoints,
      daysTouched: daysTouched,
      currentStreak: currentStreak,
      bestStreak: bestStreak,
      statsDay: statsDay,
      badges: badges,
      rewardsDirty: rewardsDirty,
    );
  }
}

/// A group as its members see it, including its habit configuration.
///
/// Habit configs live on the group document rather than in a subcollection on
/// purpose: the Today screen then needs exactly one read per group, and an
/// admin editing one habit touches a single dotted path (`habits.<key>.field`)
/// so concurrent joins and edits cannot overwrite each other.
class Group {
  const Group({
    required this.id,
    required this.name,
    required this.code,
    required this.weekStartDay,
    required this.rankingsVisible,
    required this.memberIds,
    required this.createdBy,
    required this.habits,
    this.weekStartFrom,
    this.weekStartPrev,
    this.challengesEnabled = false,
  });

  final String id;
  final String name;
  final String code;

  /// 1 = Monday … 7 = Sunday, the value that applies from [weekStartFrom].
  final int weekStartDay;

  /// Day number from which [weekStartDay] takes effect. Null means it has
  /// always been in force.
  ///
  /// Changing the start day mid-week would silently move every check-in into a
  /// different week, so a change is always parked at the next boundary.
  final int? weekStartFrom;

  /// The start day in force before [weekStartFrom].
  final int? weekStartPrev;

  final bool rankingsVisible;

  /// Group challenges are opt-in at creation and can be turned off later.
  final bool challengesEnabled;
  final List<String> memberIds;
  final String createdBy;

  /// habit key → configuration.
  final Map<String, HabitConfig> habits;

  static const maxMembers = 30;
  static const maxGroups = 10;
  static const maxHabits = 20;
  static const maxCustomHabits = 8;

  int startDayOn(int day) {
    final from = weekStartFrom;
    if (from != null && day < from) return weekStartPrev ?? weekStartDay;
    return weekStartDay;
  }

  int get weekStartToday =>
      Dates.weekStart(Dates.today(), startDayOn(Dates.today()));

  bool get hasPendingWeekStart => weekStartFrom != null;

  bool get isFull => memberIds.length >= maxMembers;

  List<HabitConfig> get habitList {
    final list = habits.values.toList();
    list.sort((a, b) {
      final slot = a.slot.index.compareTo(b.slot.index);
      if (slot != 0) return slot;
      final order = a.order.compareTo(b.order);
      if (order != 0) return order;
      return a.nameAr.compareTo(b.nameAr);
    });
    return list;
  }

  List<HabitConfig> get liveHabits =>
      habitList.where((h) => !h.isRetired).toList();

  int get customHabitCount => habits.values.where((h) => h.isCustom).length;

  factory Group.fromMap(String id, Map<String, dynamic> map) {
    final rawHabits = map['habits'];
    final rawMembers = map['memberIds'];
    return Group(
      id: id,
      name: map['name'] as String? ?? '',
      code: map['code'] as String? ?? '',
      weekStartDay: (map['weekStartDay'] as num?)?.toInt() ?? DateTime.saturday,
      weekStartFrom: Dates.parseIso(map['weekStartFrom'] as String?),
      weekStartPrev: (map['weekStartPrev'] as num?)?.toInt(),
      rankingsVisible: map['rankingsVisible'] as bool? ?? true,
      challengesEnabled: map['challengesEnabled'] as bool? ?? false,
      memberIds: [
        if (rawMembers is List)
          for (final id in rawMembers)
            if (id is String) id,
      ],
      createdBy: map['createdBy'] as String? ?? '',
      habits: {
        if (rawHabits is Map)
          for (final entry in rawHabits.entries)
            if (entry.value is Map)
              entry.key.toString(): HabitConfig.fromMap(
                entry.key.toString(),
                entry.value as Map<String, dynamic>,
              ),
      },
    );
  }
}

class Member {
  const Member({
    required this.uid,
    required this.role,
    required this.joinedDay,
    required this.displayName,
    required this.avatar,
    this.avatarColor = 0,
    this.phone = '',
  });

  final String uid;
  final String role;
  final int joinedDay;
  final String displayName;
  final int avatar;
  final int avatarColor;

  /// With country code, e.g. +213555123456. Optional; visible to the groups
  /// the person belongs to, and used for the qiyam call rotation.
  final String phone;

  bool get isAdmin => role == 'admin';

  factory Member.fromMap(String uid, Map<String, dynamic> map) {
    return Member(
      uid: uid,
      role: map['role'] as String? ?? 'member',
      joinedDay: Dates.parseIso(map['joinedDate'] as String?) ?? 0,
      displayName: map['displayName'] as String? ?? '',
      avatar: (map['avatar'] as num?)?.toInt() ?? 0,
      avatarColor: (map['avatarColor'] as num?)?.toInt() ?? 0,
      phone: map['phone'] as String? ?? '',
    );
  }
}

/// A member and their score for the displayed week, ready for the leaderboard.
class RankedMember {
  const RankedMember({
    required this.member,
    required this.score,
    required this.rank,
  });

  final Member member;
  final WeekScore score;

  /// 1-based. Ties share a rank.
  final int rank;
}

/// Rank by points, ties share a rank and fall back to alphabetical order —
/// exactly the rule in the PRD, and the reason this is a pure function.
List<RankedMember> rankMembers(
  List<Member> members,
  Map<String, WeekScore> scores,
) {
  final entries = members
      .map(
        (m) => RankedMember(
          member: m,
          score: scores[m.uid] ?? WeekScore.empty,
          rank: 0,
        ),
      )
      .toList();

  final byPoints = [...entries]
    ..sort((a, b) {
      final points = b.score.total.compareTo(a.score.total);
      if (points != 0) return points;
      return a.member.displayName.compareTo(b.member.displayName);
    });

  var lastPoints = -1;
  var lastRank = 0;
  for (var i = 0; i < byPoints.length; i++) {
    final entry = byPoints[i];
    if (entry.score.total != lastPoints) {
      lastRank = i + 1;
      lastPoints = entry.score.total;
    }
    byPoints[i] = RankedMember(
      member: entry.member,
      score: entry.score,
      rank: lastRank,
    );
  }
  return byPoints;
}
