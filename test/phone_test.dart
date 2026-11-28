import 'package:flutter_test/flutter_test.dart';
import 'package:sabikou/core/phone.dart';

void main() {
  test('accepts international forms', () {
    expect(normalizePhone('+213555123456'), '+213555123456');
    expect(normalizePhone('00213555123456'), '+213555123456');
    expect(normalizePhone('+213 555 123 456'), '+213555123456');
  });

  test('accepts local forms starting with zero', () {
    expect(normalizePhone('0555123456'), '+213555123456');
    expect(normalizePhone('07 55 12 34 56'), '+213755123456');
  });

  test('a bare number is treated as local', () {
    expect(normalizePhone('555123456'), '+213555123456');
  });

  test('validation rejects junk and too-short numbers', () {
    expect(isValidPhone(normalizePhone('0555123456')), isTrue);
    expect(isValidPhone(normalizePhone('123')), isFalse);
    expect(isValidPhone(normalizePhone('hello')), isFalse);
    expect(isValidPhone(''), isFalse);
  });
}
