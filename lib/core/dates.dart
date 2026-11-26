/// Civil-date arithmetic.
///
/// Every date in this app is a *calendar date* (year/month/day) with no time
/// and no time zone, per the PRD rule "weeks run on dates, not instants".
///
/// All math is anchored to UTC midnights, so DST, device time zones and
/// midnight-DST gaps can never shift a day or split a week. The canonical
/// representation is `dayNumber`: days since 1970-01-01.
///
/// Weekday convention matches [DateTime.weekday]: 1 = Monday … 7 = Sunday.
class Dates {
  Dates._();

  static final DateTime _epoch = DateTime.utc(1970, 1, 1);

  static const List<String> monthsAr = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static const List<String> _weekdaysAr = [
    '',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  /// Day number of a given [DateTime], ignoring its time of day.
  static int of(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).difference(_epoch).inDays;

  /// The device's current local calendar date.
  static int today() => of(DateTime.now());

  static DateTime toDate(int dayNumber) => _epoch.add(Duration(days: dayNumber));

  static int year(int n) => toDate(n).year;
  static int month(int n) => toDate(n).month;
  static int dayOfMonth(int n) => toDate(n).day;
  static int weekday(int n) => toDate(n).weekday;

  /// First day of the week containing [day] for a week that starts on
  /// [startWeekday] (1 = Monday … 7 = Sunday).
  static int weekStart(int day, int startWeekday) =>
      day - ((weekday(day) - startWeekday + 7) % 7);

  static List<int> week(int start) => List<int>.generate(7, (i) => start + i);

  static String iso(int n) {
    final d = toDate(n);
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  static int? parseIso(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    final parts = iso.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    return of(DateTime(y, m, d));
  }

  static String weekdayName(int weekday) => _weekdaysAr[weekday];

  /// "26 نوفمبر"
  static String short(int n) => '${dayOfMonth(n)} ${monthsAr[month(n) - 1]}';

  /// "الخميس، 26 نوفمبر 2026"
  static String full(int n) =>
      '${weekdayName(weekday(n))}، ${dayOfMonth(n)} ${monthsAr[month(n) - 1]} ${year(n)}';

  /// "26 نوفمبر – 2 ديسمبر"
  static String range(int start) => '${short(start)} – ${short(start + 6)}';
}
