import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';

String formatTime(TimeOfDay time, AppLocalizations l10n) {
  final minutes = time.minute.toString().padLeft(2, '0');
  final period = time.period == DayPeriod.am ? l10n.timeAm : l10n.timePm;
  return '${time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod}:$minutes $period';
}

String formatPrice(num price, String locale) {
  return NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: price % 1 == 0 ? 0 : 2)
      .format(price);
}

String formatDuration(AppLocalizations l10n, int totalMinutes) {
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (minutes == 0) {
    return l10n.hours(hours);
  }
  if (hours == 0) {
    return l10n.minutes(minutes);
  }
  return l10n.hoursAndMinutes(l10n.hours(hours), l10n.minutes(minutes));
}
