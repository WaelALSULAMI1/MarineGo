import 'package:material_ui/material_ui.dart';

/// Limits for trip listings. They match the server (backend/app/listings.py), which checks everything again.
abstract final class ListingLimits {
  static const titleMin = 3;
  static const titleMax = 120;
  static const descriptionMin = 20;
  static const descriptionMax = 2000;
  static const boatDetailsMin = 3;
  static const boatDetailsMax = 500;
  static const boatNameMin = 2;
  static const boatNameMax = 100;
  static const priceMax = 100000;
  static const capacityMax = 500;
  static const durationMinMinutes = 30;
  static const durationMaxMinutes = 720;
}

enum ListingInputError {
  required,
  tooShort,
  tooLong,
  needsLetters,
  invalidCharacters,
  invalidPrice,
  priceTooHigh,
  invalidCapacity,
  capacityTooHigh,
  endBeforeStart,
  durationTooShort,
  durationTooLong,
  invalidRegistration,
}

final _letter = RegExp(r'\p{L}', unicode: true);
final _whitespace = RegExp(r'\s+');
final _lineBreak = RegExp(r'\r\n|\r|\n');
final _extraBlankLines = RegExp(r'\n{3,}');
// Bidirectional embedding, override and isolate characters can make text display differently from what is stored.
const _bidiControls = {0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069};

/// Control characters other than the line break, and bidirectional controls.
bool _hasForbiddenCharacter(String text) => text.runes.any(
    (rune) => (rune < 0x20 && rune != 0x0A) || (rune >= 0x7F && rune <= 0x9F) || _bidiControls.contains(rune));
final _price = RegExp(r'^\d{1,6}(\.\d{1,2})?$');
final _wholeNumber = RegExp(r'^\d{1,4}$');
final _registrationNumber = RegExp(r'^[A-Z0-9][A-Z0-9 /-]{1,48}[A-Z0-9]$');

/// Trims and collapses spaces as the server does. Multi-line text keeps single blank lines between paragraphs.
String normalizeListingText(String input, {bool multiline = false}) {
  if (!multiline) {
    return input.trim().split(_whitespace).join(' ');
  }
  final lines = input.trim().split(_lineBreak).map((line) => line.trim().split(_whitespace).join(' '));
  return lines.join('\n').replaceAll(_extraBlankLines, '\n\n');
}

/// Converts Arabic-Indic digits and the Arabic decimal separator, so "١٥٠٫٥" is read as "150.5".
String normalizeNumber(String input) {
  final buffer = StringBuffer();
  for (final rune in input.trim().runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.writeCharCode(0x30 + rune - 0x06F0);
    } else if (rune == 0x066B) {
      buffer.write('.');
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// Optional fields accept an empty value; required fields do not. Lengths count characters as the server does.
ListingInputError? validateListingText(
  String? input, {
  required int min,
  required int max,
  bool optional = false,
  bool multiline = false,
}) {
  final text = normalizeListingText(input ?? '', multiline: multiline);
  if (text.isEmpty) {
    return optional ? null : ListingInputError.required;
  }
  final length = text.runes.length;
  if (length < min) {
    return ListingInputError.tooShort;
  }
  if (length > max) {
    return ListingInputError.tooLong;
  }
  if (!_letter.hasMatch(text)) {
    return ListingInputError.needsLetters;
  }
  return _hasForbiddenCharacter(text) ? ListingInputError.invalidCharacters : null;
}

/// A boat registration number as the server stores it: upper case, single spaces.
String normalizeRegistrationNumber(String input) => normalizeNumber(input).split(_whitespace).where((part) => part.isNotEmpty).join(' ').toUpperCase();

/// 3 to 50 letters, digits, spaces, '-' or '/', starting and ending with a letter or digit (backend/app/fleet.py).
ListingInputError? validateRegistrationNumber(String? input) {
  final text = normalizeRegistrationNumber(input ?? '');
  if (text.isEmpty) {
    return ListingInputError.required;
  }
  return _registrationNumber.hasMatch(text) ? null : ListingInputError.invalidRegistration;
}

ListingInputError? validatePrice(String? input) {
  final text = normalizeNumber(input ?? '');
  if (text.isEmpty) {
    return ListingInputError.required;
  }
  final value = _price.hasMatch(text) ? num.parse(text) : null;
  if (value == null || value <= 0) {
    return ListingInputError.invalidPrice;
  }
  return value > ListingLimits.priceMax ? ListingInputError.priceTooHigh : null;
}

ListingInputError? validateCapacity(String? input) {
  final text = normalizeNumber(input ?? '');
  if (text.isEmpty) {
    return ListingInputError.required;
  }
  final value = _wholeNumber.hasMatch(text) ? int.parse(text) : null;
  if (value == null || value < 1) {
    return ListingInputError.invalidCapacity;
  }
  return value > ListingLimits.capacityMax ? ListingInputError.capacityTooHigh : null;
}

int minutesBetween(TimeOfDay start, TimeOfDay end) => (end.hour * 60 + end.minute) - (start.hour * 60 + start.minute);

/// The usual departure and return time on the same day.
ListingInputError? validateSchedule(TimeOfDay? start, TimeOfDay? end) {
  if (start == null || end == null) {
    return ListingInputError.required;
  }
  final minutes = minutesBetween(start, end);
  if (minutes <= 0) {
    return ListingInputError.endBeforeStart;
  }
  if (minutes < ListingLimits.durationMinMinutes) {
    return ListingInputError.durationTooShort;
  }
  return minutes > ListingLimits.durationMaxMinutes ? ListingInputError.durationTooLong : null;
}
