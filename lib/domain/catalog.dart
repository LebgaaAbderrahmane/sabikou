import 'habit.dart';

/// The built-in catalog: the twelve habits the group already tracks in its
/// Messenger poll, in the order they appear through the day.
///
/// It lives in code, not in Firestore, so a fresh install has it offline and
/// adding a habit never costs a read. Group documents copy these values at
/// creation time and may then edit them freely.
const HabitConfig qiyam = HabitConfig(
  key: 'qiyam',
  nameAr: 'قيام الليل',
  slot: DaySlot.night,
  order: 12,
);

const HabitConfig istighfarSahar = HabitConfig(
  key: 'istighfar_sahar',
  nameAr: 'الاستغفار بالأسحار',
  slot: DaySlot.preDawn,
  order: 1,
);

const HabitConfig wakeAdhkar = HabitConfig(
  key: 'wake_adhkar',
  nameAr: 'أذكار الاستيقاظ',
  slot: DaySlot.dawn,
  order: 2,
);

const HabitConfig morningAdhkar = HabitConfig(
  key: 'morning_adhkar',
  nameAr: 'أذكار الصباح',
  slot: DaySlot.morning,
  order: 3,
);

const HabitConfig duha = HabitConfig(
  key: 'duha',
  nameAr: 'صلاة الضحى',
  slot: DaySlot.morning,
  order: 4,
);

const HabitConfig fasting = HabitConfig(
  key: 'fasting',
  nameAr: 'الصيام',
  frequency: HabitFrequency.weekdays,
  weekdays: <int>{1, 4},
  slot: DaySlot.daytime,
  order: 5,
);

const HabitConfig rawatib = HabitConfig(
  key: 'rawatib',
  nameAr: 'الرواتب',
  slot: DaySlot.daytime,
  order: 6,
);

const HabitConfig quranWird = HabitConfig(
  key: 'quran_wird',
  nameAr: 'الورد القرآني',
  slot: DaySlot.anytime,
  order: 7,
);

const HabitConfig eveningAdhkar = HabitConfig(
  key: 'evening_adhkar',
  nameAr: 'أذكار المساء',
  slot: DaySlot.evening,
  order: 8,
);

const HabitConfig suratAlMulk = HabitConfig(
  key: 'surat_mulk',
  nameAr: 'سورة الملك',
  slot: DaySlot.night,
  order: 9,
);

const HabitConfig wuduSleep = HabitConfig(
  key: 'wudu_sleep',
  nameAr: 'الوضوء قبل النوم',
  slot: DaySlot.night,
  order: 10,
);

const HabitConfig sleepAdhkar = HabitConfig(
  key: 'sleep_adhkar',
  nameAr: 'أذكار النوم',
  slot: DaySlot.night,
  order: 11,
);

/// Ordered by time of day, then by the group's own ordering.
const List<HabitConfig> catalog = <HabitConfig>[
  istighfarSahar,
  wakeAdhkar,
  morningAdhkar,
  duha,
  fasting,
  rawatib,
  quranWird,
  eveningAdhkar,
  qiyam,
  suratAlMulk,
  wuduSleep,
  sleepAdhkar,
];

/// Fast lookup used when rendering stored configs without their catalog copy.
final Map<String, HabitConfig> catalogByKey = <String, HabitConfig>{
  for (final habit in catalog) habit.key: habit,
};
