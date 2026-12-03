import '../core/dates.dart';
import '../core/strings.dart';
import 'weight.dart';

enum HabitFrequency { daily, weekdays, weekly }

/// Where a habit sits in the person's day. Purely presentational: it decides
/// grouping and order on the Today screen, never whether a tick counts.
enum DaySlot { preDawn, dawn, morning, daytime, evening, night, anytime }

/// One habit **as configured inside one group**.
///
/// The same catalog habit can be daily in one group and Mondays/Thursdays in
/// another: frequency lives here, not on the catalog entry. The habit `key` is
/// the identity that makes one tick count everywhere.
class HabitConfig {
  const HabitConfig({
    required this.key,
    required this.nameAr,
    this.note = '',
    this.frequency = HabitFrequency.daily,
    this.weekdays = const <int>{},
    this.slot = DaySlot.anytime,
    this.activeFrom,
    this.activeTo,
    this.order = 0,
    this.isCustom = false,
    this.weight = 1,
    this.remindMinutes,
    this.remindMessage = '',
    this.remindQuoteId = '',
    this.remindQuoteText = '',
    this.qiyamCallEnabled = false,
    this.qiyamMinutes = 4 * 60,
  });

  final String key;
  final String nameAr;

  /// Optional detail the group wrote for itself, e.g. "صفحة واحدة بعد الفجر".
  /// Shown to the group's members, never used in scoring.
  final String note;
  final HabitFrequency frequency;

  /// 1 = Monday … 7 = Sunday. Only meaningful for [HabitFrequency.weekdays].
  final Set<int> weekdays;
  final DaySlot slot;

  /// Day numbers. `activeTo` is inclusive.
  final int? activeFrom;
  final int? activeTo;
  final int order;
  final bool isCustom;

  /// Points earned for one completion, and the share one scheduled day adds to
  /// the weekly maximum. Set by the group's admin, 1..10.
  final int weight;

  /// Group-level reminder: one setting, every member's phone notifies at the
  /// same local time. Null means no reminder.
  final int? remindMinutes;

  /// Optional line the admin wrote; falls back to a generic nudge.
  final String remindMessage;

  /// Id from [reminderQuotes], or empty for none.
  final String remindQuoteId;

  /// Free text the admin writes, verbatim (verse or hadith with its source).
  /// Takes precedence over [remindQuoteId], which stays for habits saved before
  /// the editor switched to an input.
  final String remindQuoteText;

  /// Only meaningful on the qiyam habit: rotate one caller per night who phones
  /// the rest of the group before qiyam.
  final bool qiyamCallEnabled;
  final int qiyamMinutes;

  bool get hasReminder => remindMinutes != null;

  bool get isRetired {
    final today = Dates.today();
    return activeTo != null && activeTo! < today;
  }

  /// Whether this habit is scheduled on [day].
  bool activeOn(int day) {
    if (activeFrom != null && day < activeFrom!) return false;
    if (activeTo != null && day > activeTo!) return false;
    if (frequency == HabitFrequency.weekdays) {
      return weekdays.contains(Dates.weekday(day));
    }
    return true;
  }

  String get frequencyLabel {
    switch (frequency) {
      case HabitFrequency.daily:
        return S.daily;
      case HabitFrequency.weekly:
        return S.weekly;
      case HabitFrequency.weekdays:
        final sorted = weekdays.toList()..sort();
        if (sorted.isEmpty) return S.onDays;
        return sorted.map(Dates.weekdayName).join('، ');
    }
  }

  String get slotLabel => S.slotLabels[slot.name] ?? '';

  HabitConfig copyWith({
    String? nameAr,
    String? note,
    HabitFrequency? frequency,
    Set<int>? weekdays,
    DaySlot? slot,
    int? activeFrom,
    int? activeTo,
    int? order,
    int? weight,
    int? remindMinutes,
    bool clearReminder = false,
    String? remindMessage,
    String? remindQuoteId,
    String? remindQuoteText,
    bool? qiyamCallEnabled,
    int? qiyamMinutes,
  }) {
    return HabitConfig(
      key: key,
      nameAr: nameAr ?? this.nameAr,
      note: note ?? this.note,
      frequency: frequency ?? this.frequency,
      weekdays: weekdays ?? this.weekdays,
      slot: slot ?? this.slot,
      activeFrom: activeFrom ?? this.activeFrom,
      activeTo: activeTo ?? this.activeTo,
      order: order ?? this.order,
      isCustom: isCustom,
      weight: weight ?? this.weight,
      remindMinutes: clearReminder
          ? null
          : (remindMinutes ?? this.remindMinutes),
      remindMessage: remindMessage ?? this.remindMessage,
      remindQuoteId: remindQuoteId ?? this.remindQuoteId,
      remindQuoteText: remindQuoteText ?? this.remindQuoteText,
      qiyamCallEnabled: qiyamCallEnabled ?? this.qiyamCallEnabled,
      qiyamMinutes: qiyamMinutes ?? this.qiyamMinutes,
    );
  }

  Map<String, dynamic> toMap() => {
    'key': key,
    'nameAr': nameAr,
    'note': note,
    'frequency': frequency.name,
    'weekdays': (weekdays.toList()..sort()),
    'slot': slot.name,
    'activeFrom': activeFrom == null ? null : Dates.iso(activeFrom!),
    'activeTo': activeTo == null ? null : Dates.iso(activeTo!),
    'order': order,
    'isCustom': isCustom,
    'weight': weight,
    'remindMinutes': remindMinutes,
    'remindMessage': remindMessage,
    'remindQuoteId': remindQuoteId,
    'remindQuoteText': remindQuoteText,
    'qiyamCallEnabled': qiyamCallEnabled,
    'qiyamMinutes': qiyamMinutes,
  };

  factory HabitConfig.fromMap(String key, Map<String, dynamic> map) {
    final rawDays = map['weekdays'];
    final days = <int>{
      if (rawDays is List)
        for (final d in rawDays)
          if (d is int) d,
    };
    return HabitConfig(
      key: map['key'] as String? ?? key,
      nameAr: map['nameAr'] as String? ?? '',
      note: map['note'] as String? ?? '',
      frequency: HabitFrequency.values.firstWhere(
        (f) => f.name == map['frequency'],
        orElse: () => HabitFrequency.daily,
      ),
      weekdays: days,
      slot: DaySlot.values.firstWhere(
        (s) => s.name == map['slot'],
        orElse: () => DaySlot.anytime,
      ),
      activeFrom: Dates.parseIso(map['activeFrom'] as String?),
      activeTo: Dates.parseIso(map['activeTo'] as String?),
      order: (map['order'] as num?)?.toInt() ?? 0,
      isCustom: map['isCustom'] as bool? ?? false,
      weight: clampWeight(map['weight']),
      remindMinutes: (map['remindMinutes'] as num?)?.toInt(),
      remindMessage: map['remindMessage'] as String? ?? '',
      remindQuoteId: map['remindQuoteId'] as String? ?? '',
      remindQuoteText: map['remindQuoteText'] as String? ?? '',
      qiyamCallEnabled: map['qiyamCallEnabled'] as bool? ?? false,
      qiyamMinutes: (map['qiyamMinutes'] as num?)?.toInt() ?? 4 * 60,
    );
  }
}
