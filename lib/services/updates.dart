import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// A newer build published as a GitHub release.
class UpdateInfo {
  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    this.notes = '',
  });

  final int versionCode;
  final String versionName;
  final String apkUrl;
  final String notes;

  factory UpdateInfo.fromJson(Map<String, dynamic> json) {
    return UpdateInfo(
      versionCode: (json['versionCode'] as num?)?.toInt() ?? 0,
      versionName: json['versionName'] as String? ?? '',
      apkUrl: json['apkUrl'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
    );
  }
}

/// Checks for a newer build without a server.
///
/// The app is handed out as an APK, so updates follow the same route: a GitHub
/// release carries the new APK plus a tiny `update.json`. That URL always
/// resolves to the newest release, needs no API token and has no rate limit
/// worth worrying about at this size.
///
/// Nothing here is required for the app to work: any failure (offline, private
/// repo, no releases yet) returns null and the person simply keeps using the
/// version they have.
class Updates {
  Updates._();

  static const String feed =
      'https://github.com/LegbaaAbderrahmane/sabikou/releases/latest/download/update.json';

  static Future<UpdateInfo?> check() async {
    try {
      final response = await http
          .get(Uri.parse(feed))
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;

      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic>) return null;
      final info = UpdateInfo.fromJson(data);
      if (info.apkUrl.isEmpty) return null;

      final current = int.tryParse(
        (await PackageInfo.fromPlatform()).buildNumber,
      );
      if (current == null) return null;

      return info.versionCode > current ? info : null;
    } catch (_) {
      return null;
    }
  }
}
