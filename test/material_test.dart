import 'package:flutter_test/flutter_test.dart';
import 'package:sabikou/domain/material.dart';

void main() {
  group('YouTube thumbnails', () {
    test('watch, short, shorts and embed links yield the same id', () {
      const id = 'dQw4w9WgXcQ';
      for (final url in [
        'https://www.youtube.com/watch?v=$id',
        'https://youtube.com/watch?v=$id&t=10s',
        'https://youtu.be/$id',
        'https://youtu.be/$id?si=abc',
        'https://www.youtube.com/shorts/$id',
        'https://www.youtube.com/embed/$id',
        'https://m.youtube.com/watch?v=$id',
        'https://music.youtube.com/watch?v=$id',
      ]) {
        expect(youTubeVideoId(url), id, reason: url);
      }
    });

    test('other links and malformed ids return null', () {
      expect(youTubeVideoId('https://example.com/video'), isNull);
      expect(youTubeVideoId('https://www.youtube.com/watch?v=short'), isNull);
      expect(youTubeVideoId('not a url'), isNull);
    });

    test('material weight defaults to one and is clamped', () {
      final plain = StudyMaterial.fromMap('m', const {});
      expect(plain.weight, 1);
      final heavy = StudyMaterial.fromMap('m', const {'weight': 99});
      expect(heavy.weight, 10);
      final zero = StudyMaterial.fromMap('m', const {'weight': 0});
      expect(zero.weight, 1);
    });
  });
}
