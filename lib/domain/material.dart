import '../core/dates.dart';
import 'weight.dart';

/// A one-off study item an admin assigns to a group.
///
/// It is either for a single day or for a whole week. There is no clock and no
/// countdown: members open the link and tick it when they are done, and the
/// weekly bonus is counted from the week the material belongs to.
enum MaterialPeriod { day, week }

class StudyMaterial {
  const StudyMaterial({
    required this.id,
    required this.title,
    required this.url,
    required this.period,
    required this.day,
    required this.weekStart,
    this.details = '',
    this.createdBy = '',
    this.weight = 1,
  });

  final String id;
  final String title;
  final String details;
  final String url;
  final MaterialPeriod period;

  /// The calendar day for a day-scoped material; for a weekly one this is the
  /// first day of its week, kept so sorting and labels stay trivial.
  final int day;

  /// The group week this material counts towards. Computed with the group's
  /// own week start when it is created.
  final int weekStart;
  final String createdBy;

  /// Points added to the week's board when a member ticks this material.
  /// Set by the group's admin, 1..10.
  final int weight;

  bool get isDaily => period == MaterialPeriod.day;

  int get sortKey => isDaily ? day : weekStart;

  String get periodLabel =>
      isDaily ? Dates.full(day) : 'أسبوع ${Dates.range(weekStart)}';

  Map<String, dynamic> toMap() => {
    'title': title,
    'details': details,
    'url': url,
    'period': period.name,
    'day': day,
    'weekStart': weekStart,
    'createdBy': createdBy,
    'weight': weight,
  };

  factory StudyMaterial.fromMap(String id, Map<String, dynamic> map) {
    final rawPeriod = map['period'] as String? ?? 'day';
    return StudyMaterial(
      id: id,
      title: map['title'] as String? ?? '',
      details: map['details'] as String? ?? '',
      url: map['url'] as String? ?? '',
      period: rawPeriod == 'week' ? MaterialPeriod.week : MaterialPeriod.day,
      day: (map['day'] as num?)?.toInt() ?? Dates.today(),
      weekStart: (map['weekStart'] as num?)?.toInt() ?? Dates.today(),
      createdBy: map['createdBy'] as String? ?? '',
      weight: clampWeight(map['weight']),
    );
  }
}

/// One member's tick for one material.
class MaterialEntry {
  const MaterialEntry({
    required this.uid,
    required this.materialId,
    required this.weekStart,
    required this.day,
    this.weight = 0,
  });

  final String uid;
  final String materialId;
  final int weekStart;
  final int day;

  /// The material's weight when it was ticked, so editing it later cannot
  /// rewrite a week that has already been scored. Zero on old ticks.
  final int weight;

  factory MaterialEntry.fromMap(Map<String, dynamic> map) {
    return MaterialEntry(
      uid: map['uid'] as String? ?? '',
      materialId: map['materialId'] as String? ?? '',
      weekStart: (map['weekStart'] as num?)?.toInt() ?? 0,
      day: (map['day'] as num?)?.toInt() ?? 0,
      weight: (map['weight'] as num?)?.toInt() ?? 0,
    );
  }
}

/// The 11-character id of a YouTube video, or null when the link is not one.
///
/// Covers the URL shapes admins actually paste: watch links, youtu.be short
/// links, shorts, live and embed pages.
String? youTubeVideoId(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null) return null;
  final host = uri.host.toLowerCase().replaceFirst('www.', '');
  final segments = uri.pathSegments;
  String? candidate;
  if (host == 'youtu.be' || host == 'youtube-nocookie.com') {
    candidate = segments.isEmpty ? null : segments.first;
  } else if (host == 'youtube.com' ||
      host == 'm.youtube.com' ||
      host == 'music.youtube.com') {
    final queryId = uri.queryParameters['v'];
    if (queryId != null) {
      candidate = queryId;
    } else if (segments.length >= 2 &&
        (segments.first == 'shorts' ||
            segments.first == 'embed' ||
            segments.first == 'live')) {
      candidate = segments[1];
    }
  }
  if (candidate == null) return null;
  final id = candidate.split('&').first.split('?').first;
  return RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id) ? id : null;
}
