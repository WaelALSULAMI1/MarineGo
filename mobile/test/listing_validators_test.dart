import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/l10n/listing_messages.dart';
import 'package:marinego/services/listing_validators.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

ListingInputError? title(String? value, {bool optional = false}) =>
    validateListingText(value, min: ListingLimits.titleMin, max: ListingLimits.titleMax, optional: optional);

void main() {
  group('text fields', () {
    test('required text cannot be blank', () {
      expect(title(null), ListingInputError.required);
      expect(title('   '), ListingInputError.required);
    });

    test('optional text may be empty but is checked when given', () {
      expect(title('', optional: true), isNull);
      expect(title('  ', optional: true), isNull);
      expect(title('!!!', optional: true), ListingInputError.needsLetters);
    });

    test('length limits apply after spaces are collapsed, counting characters', () {
      expect(title('  a   b  '), isNull);
      expect(title('ab'), ListingInputError.tooShort);
      expect(title('a' * 120), isNull);
      expect(title('a' * 121), ListingInputError.tooLong);
      expect(title('رحلة'), isNull);
    });

    test('text must contain letters and no control or direction-override characters', () {
      expect(title('12345'), ListingInputError.needsLetters);
      expect(title('Trip${String.fromCharCode(0)}name'), ListingInputError.invalidCharacters);
      expect(title('Trip ${String.fromCharCode(0x202E)}name'), ListingInputError.invalidCharacters);
    });

    test('multi-line text keeps paragraphs but drops extra blank lines and spaces', () {
      expect(normalizeListingText('  first   line \n\n\n\n second  ', multiline: true), 'first line\n\nsecond');
      expect(normalizeListingText('  one \n two  '), 'one two');
    });
  });

  group('numbers', () {
    test('price must be positive with at most two decimals and within the limit', () {
      for (final valid in ['1', '150', '150.5', '150.50', '100000', ' 99 ']) {
        expect(validatePrice(valid), isNull, reason: valid);
      }
      expect(validatePrice(''), ListingInputError.required);
      for (final invalid in ['0', '0.00', '-5', 'abc', '10.555', '1e3', '1,000', 'NaN']) {
        expect(validatePrice(invalid), ListingInputError.invalidPrice, reason: invalid);
      }
      expect(validatePrice('100000.01'), ListingInputError.priceTooHigh);
    });

    test('capacity must be a whole number from 1 to 500', () {
      expect(validateCapacity('1'), isNull);
      expect(validateCapacity('500'), isNull);
      expect(validateCapacity(''), ListingInputError.required);
      for (final invalid in ['0', '-1', '2.5', 'ten']) {
        expect(validateCapacity(invalid), ListingInputError.invalidCapacity, reason: invalid);
      }
      expect(validateCapacity('501'), ListingInputError.capacityTooHigh);
    });

    test('Arabic-Indic digits and the Arabic decimal separator are accepted', () {
      expect(normalizeNumber('١٥٠٫٥'), '150.5');
      expect(normalizeNumber('۱۲'), '12');
      expect(validatePrice('١٥٠٫٥'), isNull);
      expect(validateCapacity('١٢'), isNull);
    });
  });

  test('maps link is optional but must be a Google Maps share link', () {
    expect(validateMapsUrl(''), isNull);
    expect(validateMapsUrl('https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8?g_st=iw'), isNull);
    for (final invalid in ['https://example.com/map', 'http://maps.app.goo.gl/abc', 'javascript:alert(1)']) {
      expect(validateMapsUrl(invalid), ListingInputError.invalidMapsUrl, reason: invalid);
    }
  });

  test('schedule needs both times, a later return and a reasonable duration', () {
    const nine = TimeOfDay(hour: 9, minute: 0);
    expect(validateSchedule(null, nine), ListingInputError.required);
    expect(validateSchedule(nine, const TimeOfDay(hour: 11, minute: 30)), isNull);
    expect(validateSchedule(nine, nine), ListingInputError.endBeforeStart);
    expect(validateSchedule(nine, const TimeOfDay(hour: 8, minute: 0)), ListingInputError.endBeforeStart);
    expect(validateSchedule(nine, const TimeOfDay(hour: 9, minute: 20)), ListingInputError.durationTooShort);
    expect(validateSchedule(nine, const TimeOfDay(hour: 21, minute: 1)), ListingInputError.durationTooLong);
    expect(validateSchedule(nine, const TimeOfDay(hour: 21, minute: 0)), isNull);
  });

  test('every error has an Arabic and an English message', () {
    for (final error in ListingInputError.values) {
      final ar = listingInputErrorText(error, arabic, min: 3, max: 120);
      final en = listingInputErrorText(error, english, min: 3, max: 120);
      expect(ar, isNotEmpty);
      expect(en, isNotEmpty);
      expect(ar, isNot(en), reason: error.name);
    }
    expect(listingInputErrorText(ListingInputError.priceTooHigh, english), contains('100000'));
    expect(listingInputErrorText(ListingInputError.durationTooLong, arabic), contains('12'));
  });
}
