import 'entities.dart';

/// Who is calling the group tonight, and who has stepped back.
///
/// Resolution is deterministic: every client computes the same rotation from
/// the same member list and date, so no server has to hand out assignments.
class Duty {
  const Duty({
    this.overrideUid = '',
    this.declined = const <String>{},
  });

  /// Set by an admin to take over tonight's turn.
  final String overrideUid;
  final Set<String> declined;

  Map<String, dynamic> toMap() => {
    'overrideUid': overrideUid,
    'declined': declined.toList(),
  };

  factory Duty.fromMap(Map<String, dynamic> map) {
    final raw = map['declined'];
    return Duty(
      overrideUid: map['overrideUid'] as String? ?? '',
      declined: raw is List
          ? {
              for (final uid in raw)
                if (uid is String) uid,
            }
          : const <String>{},
    );
  }
}

/// The night a duty belongs to: today's qiyam if it has not happened yet,
/// otherwise tomorrow's. That way the card is visible for a full day before the
/// call instead of appearing at midnight with four hours' notice.
int nightDayFor({required DateTime now, required int qiyamMinutes}) {
  final today = DateTime(now.year, now.month, now.day);
  final todayMinutes = now.hour * 60 + now.minute;
  final day = _dayNumber(today);
  return todayMinutes < qiyamMinutes ? day : day + 1;
}

int _dayNumber(DateTime d) {
  final utc = DateTime.utc(d.year, d.month, d.day);
  return utc.difference(DateTime.utc(1970, 1, 1)).inDays;
}

/// The caller for [nightDay], or an empty string when the group has nobody.
///
/// Order is by join date, then uid, so two devices always agree. An admin
/// override wins; otherwise the rotation advances one member per night and
/// skips anyone who declined.
String resolveCaller({
  required List<Member> members,
  required int nightDay,
  Duty? duty,
}) {
  if (members.isEmpty) return '';
  final eligible = [...members]..sort((a, b) {
    final joined = a.joinedDay.compareTo(b.joinedDay);
    if (joined != 0) return joined;
    return a.uid.compareTo(b.uid);
  });

  if (duty != null && duty.overrideUid.isNotEmpty) {
    for (final member in eligible) {
      if (member.uid == duty.overrideUid) return member.uid;
    }
  }

  final declined = duty?.declined ?? const <String>{};
  final start = nightDay % eligible.length;
  for (var i = 0; i < eligible.length; i++) {
    final member = eligible[(start + i) % eligible.length];
    if (!declined.contains(member.uid)) return member.uid;
  }
  // Everyone declined: keep the rotation rather than leaving the night empty.
  return eligible[start].uid;
}

/// Members to call: everyone except the caller, those without a number last.
List<Member> callList(List<Member> members, String callerUid) {
  final list = members.where((m) => m.uid != callerUid).toList();
  list.sort((a, b) {
    final hasPhone = (b.phone.isNotEmpty ? 1 : 0) - (a.phone.isNotEmpty ? 1 : 0);
    if (hasPhone != 0) return hasPhone;
    final joined = a.joinedDay.compareTo(b.joinedDay);
    if (joined != 0) return joined;
    return a.displayName.compareTo(b.displayName);
  });
  return list;
}
