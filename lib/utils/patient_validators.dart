class PatientValidators {
  PatientValidators._();

  static final RegExp _arabicOnlyNameRegExp = RegExp(r'^[\u0600-\u06FF\s]+$');
  static final RegExp _asciiDigitsOnlyRegExp = RegExp(r'^[0-9]+$');

  static bool isArabicName(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty && _arabicOnlyNameRegExp.hasMatch(trimmed);
  }

  static bool isAsciiDigits(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty && _asciiDigitsOnlyRegExp.hasMatch(trimmed);
  }
}
