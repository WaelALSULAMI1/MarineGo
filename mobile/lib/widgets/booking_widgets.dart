import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/booking_messages.dart';
import '../models/booking.dart';
import '../models/trip.dart';
import '../theme/app_theme.dart';
import 'admin_ui.dart';

/// Booking screens read best at a comfortable width, centred on large screens.
class BookingPage extends StatelessWidget {
  const BookingPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md), child: child),
      ),
    );
  }
}

(IconData, Color) bookingStatusStyle(BookingStatus status) => switch (status) {
      BookingStatus.pending => (Icons.hourglass_top, AppColors.gold),
      BookingStatus.confirmed => (Icons.verified_outlined, AppColors.success),
      BookingStatus.cancelled => (Icons.block, AppColors.muted),
      BookingStatus.completed => (Icons.flag_outlined, AppColors.navyLight),
    };

class BookingStatusPill extends StatelessWidget {
  const BookingStatusPill({super.key, required this.status});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = bookingStatusStyle(status);
    return StatusPill(label: status.label(AppLocalizations.of(context)), icon: icon, color: color);
  }
}

(IconData, Color) paymentStatusStyle(PaymentStatus status) => switch (status) {
      PaymentStatus.pending => (Icons.hourglass_top, AppColors.gold),
      PaymentStatus.held => (Icons.lock_outline, AppColors.teal),
      PaymentStatus.released => (Icons.task_alt, AppColors.success),
      PaymentStatus.refunded => (Icons.undo, AppColors.navyLight),
      PaymentStatus.cancelled => (Icons.block, AppColors.muted),
    };

class PaymentStatusPill extends StatelessWidget {
  const PaymentStatusPill({super.key, required this.status});

  final PaymentStatus status;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = paymentStatusStyle(status);
    return StatusPill(label: status.label(AppLocalizations.of(context)), icon: icon, color: color);
  }
}

/// Marks every place a payment is shown: the escrow is a simulation and no real money is involved.
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return StatusPill(
      label: AppLocalizations.of(context).demoSimulation,
      icon: Icons.science_outlined,
      color: AppColors.error,
    );
  }
}

/// Asks before an action that cannot be undone. Returns true only when the person confirms.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  required String keepLabel,
  required IconData icon,
  Color color = AppColors.teal,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: Icon(icon, color: color, size: 32),
      title: Text(title, textAlign: TextAlign.center),
      content: Text(body, textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
          child: Text(keepLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size(120, 48)),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Minus, count and plus with 48 px buttons. The count is read out together with its label.
class SeatStepper extends StatelessWidget {
  const SeatStepper({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final change = onChanged;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: l10n.fewerSeats,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          onPressed: change == null || value <= min ? null : () => change(value - 1),
          icon: const Icon(Icons.remove),
        ),
        Semantics(
          label: '$label: $value',
          liveRegion: true,
          excludeSemantics: true,
          child: SizedBox(
            width: 56,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
          ),
        ),
        IconButton.outlined(
          tooltip: l10n.moreSeats,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          onPressed: change == null || value >= max ? null : () => change(value + 1),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// "150 SAR × 3" for seats, "Whole boat" for a charter, followed by the total.
class PriceBreakdown extends StatelessWidget {
  const PriceBreakdown({
    super.key,
    required this.pricingUnit,
    required this.unitPrice,
    required this.seats,
    required this.total,
  });

  final PricingUnit pricingUnit;
  final num? unitPrice;
  final int seats;
  final num? total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final unit = unitPrice;
    final amount = total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                pricingUnit == PricingUnit.perSeat
                    ? l10n.priceTimesSeats(unit == null ? l10n.priceNotRecorded : sar(unit, l10n), seats)
                    : l10n.priceWholeBoat,
                style: textTheme.bodyLarge?.copyWith(color: AppColors.muted),
              ),
            ),
            if (pricingUnit == PricingUnit.perBoat && unit != null)
              Text(sar(unit, l10n), style: textTheme.bodyLarge?.copyWith(color: AppColors.muted)),
          ],
        ),
        const Divider(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: Text(l10n.totalLabel, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            Text(
              amount == null ? l10n.priceNotRecorded : sar(amount, l10n),
              style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
          ],
        ),
      ],
    );
  }
}

/// Label and value rows, used for the trip, date, times and party of a booking.
class DetailRows extends StatelessWidget {
  const DetailRows({super.key, required this.rows});

  final List<(IconData, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        for (final (icon, label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm - 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.teal, size: 22),
                const SizedBox(width: AppSpacing.md - 4),
                Expanded(child: Text(label, style: textTheme.bodyLarge?.copyWith(color: AppColors.muted))),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  flex: 2,
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The rows describing one departure and party, shared by the review and booking details screens.
List<(IconData, String, String)> departureRows({
  required AppLocalizations l10n,
  required BookingType bookingType,
  required DateTime departureAt,
  required DateTime? returnAt,
  required int seats,
}) {
  return [
    (Icons.event_outlined, l10n.departureDateLabel, formatSaudiDay(departureAt, l10n)),
    (Icons.login, l10n.startTimeLabel, formatSaudiTime(departureAt, l10n)),
    if (returnAt != null) (Icons.logout, l10n.endTimeLabel, formatSaudiTime(returnAt, l10n)),
    (Icons.groups_outlined, l10n.bookingTypeLabel, bookingType.label(l10n)),
    (
      Icons.people_outline,
      bookingType == BookingType.shared ? l10n.seatsLabel : l10n.partySizeLabel,
      l10n.passengers(seats),
    ),
  ];
}

/// "MM:SS", rounded up, so 00:00 is shown exactly when the time is up.
String formatCountdown(Duration left) {
  final seconds = (left.inMilliseconds + 999) ~/ 1000;
  return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// The time left to pay an unpaid booking, counted down every second (red under two minutes) from [left], the
/// server's remaining time when the booking was received. Elapsed time is measured with a [Stopwatch], not the device
/// clock, and a new [left] starts the count again. Nothing is sent to the server while it counts. When the time is
/// up, [onExpired] runs once; the server still decides whether a payment is accepted.
class HoldCountdown extends StatefulWidget {
  const HoldCountdown({super.key, required this.left, required this.onExpired, this.newStopwatch = Stopwatch.new});

  final Duration left;
  final VoidCallback onExpired;

  /// Creates the stopwatch that measures the time since [left] was received; tests replace it.
  final Stopwatch Function() newStopwatch;

  static const warning = Duration(minutes: 2);

  @override
  State<HoldCountdown> createState() => _HoldCountdownState();
}

class _HoldCountdownState extends State<HoldCountdown> {
  late Stopwatch _elapsed;
  Timer? _timer;
  late Duration _shown;
  bool _expiredReported = false;

  Duration _remaining() {
    final left = widget.left - _elapsed.elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  /// Starts counting from [HoldCountdown.left], with a running timer unless the time is already up.
  void _anchor() {
    _timer?.cancel();
    _elapsed = widget.newStopwatch()..start();
    _expiredReported = false;
    _shown = _remaining();
    if (_shown == Duration.zero) {
      _timer = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _tick());
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  @override
  void initState() {
    super.initState();
    _anchor();
  }

  @override
  void didUpdateWidget(HoldCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.left != oldWidget.left) {
      _anchor(); // fresh server data: count from it, restarting the timer even if it had stopped at 00:00
    }
  }

  void _tick() {
    if (!mounted) {
      return;
    }
    setState(() => _shown = _remaining());
    if (_shown == Duration.zero) {
      _timer?.cancel();
      if (!_expiredReported) {
        _expiredReported = true;
        widget.onExpired();
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _elapsed.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = _shown < HoldCountdown.warning ? AppColors.error : AppColors.ink;
    return Row(
      children: [
        Icon(Icons.timer_outlined, size: 20, color: color),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            l10n.holdTimeLeft(formatCountdown(_shown)),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
