/// Normalises what people actually type into an E.164 number.
///
/// Accepts `+213555123456`, `00213555123456`, `0555123456` and a bare
/// `555123456`. The local forms assume +213, which is the pilot's country; a
/// country picker can replace the default later without touching callers.
String normalizePhone(String input) {
  var value = input.replaceAll(RegExp(r'[\s\-().]'), '');
  if (value.isEmpty) return '';
  if (value.startsWith('00')) value = '+${value.substring(2)}';
  if (value.startsWith('+')) return value;
  if (value.startsWith('0')) return '+213${value.substring(1)}';
  if (RegExp(r'^\d+$').hasMatch(value)) return '+213$value';
  return value;
}

bool isValidPhone(String normalized) =>
    RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(normalized);
