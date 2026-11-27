import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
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
/// The app is handed out as an APK, so updates follow the same route: Firebase
/// Hosting serves the newest APK plus a tiny `update.json`. No API token, no
/// rate limit worth worrying about at this size, and it keeps working whatever
/// the state of the source repository.
///
/// Nothing here is required for the app to work: any failure (offline, private
/// repo, no releases yet) returns null and the person simply keeps using the
/// version they have.
class Updates {
  Updates._();

  static const String feed = 'https://sabikou-app.web.app/update.json';

  /// Semantic versions, not Android version codes: Flutter's `--split-per-abi`
  /// rewrites the version code per ABI (0.1.3+4 became 2004 on arm64), so
  /// comparing codes across a published bundle and an installed APK is
  /// meaningless. The version name is identical everywhere.
  static bool isNewer(String remote, String installed) {
    final a = _parts(remote);
    final b = _parts(installed);
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i] > b[i];
    }
    return false;
  }

  static List<int> _parts(String version) {
    final core = version.split('+').first.split('-').first;
    final parts = core
        .split('.')
        .map((p) => int.tryParse(p.trim()) ?? 0)
        .toList();
    while (parts.length < 3) {
      parts.add(0);
    }
    return parts.take(3).toList();
  }

  static Future<String> currentVersionLabel() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return '${info.version} (${info.buildNumber})';
    } catch (_) {
      return '';
    }
  }

  /// [client] and [installedVersion] exist so the logic can be tested without
  /// a device: every failure path here is silent by design, which is exactly the
  /// kind of code that needs a net under it.
  static Future<UpdateInfo?> check({
    http.Client? client,
    String? installedVersion,
  }) async {
    final owned = client == null;
    final c = client ?? http.Client();
    try {
      final response = await c
          .get(Uri.parse(feed))
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;

      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic>) return null;
      final info = UpdateInfo.fromJson(data);
      if (info.apkUrl.isEmpty) return null;

      final raw =
          installedVersion ?? (await PackageInfo.fromPlatform()).version;
      final newer = isNewer(info.versionName, raw);
      debugPrint(
        'update check: installed=$raw remote=${info.versionName} '
        'newer=$newer',
      );
      return newer ? info : null;
    } catch (error) {
      debugPrint('update check failed: $error');
      return null;
    } finally {
      if (owned) c.close();
    }
  }
}
