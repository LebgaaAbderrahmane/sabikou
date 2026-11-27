import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sabikou/services/updates.dart';

UpdateInfo seed({int versionCode = 5, String apkUrl = 'https://x/y.dat'}) {
  return UpdateInfo(
    versionCode: versionCode,
    versionName: '0.1.4',
    apkUrl: apkUrl,
    notes: 'notes',
  );
}

MockClient serving(Object body, {int status = 200}) {
  return MockClient(
    (_) async => http.Response(
      body is String ? body : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    ),
  );
}

Map<String, dynamic> payload({
  int versionCode = 5,
  String apkUrl = 'https://x/y.dat',
}) => {
  'versionCode': versionCode,
  'versionName': '0.1.4',
  'apkUrl': apkUrl,
  'notes': 'ملاحظات',
};

void main() {
  test('a newer version is offered', () async {
    final info = await Updates.check(
      client: serving(payload()),
      installedVersion: '0.1.3',
    );
    expect(info?.versionName, '0.1.4');
  });

  test('version names compare numerically, not as text', () {
    expect(Updates.isNewer('0.1.10', '0.1.9'), isTrue);
    expect(Updates.isNewer('0.10.4', '0.2.0'), isTrue);
    expect(Updates.isNewer('0.2.0', '0.10.4'), isFalse);
    expect(Updates.isNewer('0.1.4', '0.1.4'), isFalse);
    expect(Updates.isNewer('0.1.3', '0.1.4'), isFalse);
    expect(Updates.isNewer('', '0.1.3'), isFalse);
    expect(Updates.isNewer('0.1', '0.0.9'), isTrue);
  });

  test('the same version is not offered', () async {
    expect(
      await Updates.check(
        client: serving(payload()),
        installedVersion: '0.1.4',
      ),
      isNull,
    );
  });

  test('an older version is not offered', () async {
    expect(
      await Updates.check(
        client: serving({...payload(), 'versionName': '0.1.2'}),
        installedVersion: '0.1.4',
      ),
      isNull,
    );
  });

  test('a non-200 response is ignored', () async {
    expect(
      await Updates.check(
        client: serving('not found', status: 404),
        installedVersion: '0.1.3',
      ),
      isNull,
    );
  });

  test('malformed json is ignored', () async {
    expect(
      await Updates.check(
        client: serving('{not json'),
        installedVersion: '0.1.3',
      ),
      isNull,
    );
  });

  test('an empty download url is ignored', () async {
    expect(
      await Updates.check(
        client: serving(payload(apkUrl: '')),
        installedVersion: '0.1.3',
      ),
      isNull,
    );
  });

  test('an unparsable installed version is treated as oldest', () async {
    // PackageInfo always gives something like 0.1.3 on Android; a missing value
    // must not silently block every future update, and must not crash either.
    expect(
      await Updates.check(client: serving(payload()), installedVersion: 'dev'),
      isNotNull,
    );
  });

  test('arabic notes survive the round trip', () async {
    final info = await Updates.check(
      client: serving(payload()),
      installedVersion: '0.0.1',
    );
    expect(info?.notes, 'ملاحظات');
  });
}
