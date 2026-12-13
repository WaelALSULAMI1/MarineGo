import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/booking_messages.dart';
import '../models/booking.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/auth_fields.dart';
import '../widgets/booking_widgets.dart';
import '../widgets/language_button.dart';
import '../widgets/review_widgets.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';
import '../widgets/trip_image.dart';
import 'my_bookings_screen.dart';
import 'passenger_details_screen.dart';

/// One of the customer's bookings: what was booked, its status, and cancellation while it is allowed.
/// Opened right after booking with [justCreated], it starts with the confirmation.
class BookingDetailsScreen extends StatefulWidget {
  const BookingDetailsScreen({
    super.key,
    required this.auth,
    required this.onToggleLanguage,
    required this.bookingId,
    this.initial,
    this.justCreated = false,
  });

  final AuthController auth;
  final VoidCallback onToggleLanguage;
  final int bookingId;
  final Booking? initial;
  final bool justCreated;

  @override
  State<BookingDetailsScreen> createState() => _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends State<BookingDetailsScreen> with WidgetsBindingObserver {
  late Booking? _booking = widget.initial;
  Object? _loadError;
  bool _cancelling = false;
  String? _cancelFailure;
  bool _paymentBusy = false;
  String? _paymentFailure;

  /// The time to pay ran out on this device, or the server refused the payment for it; payment stays disabled.
  bool _holdOver = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_booking == null) {
      _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back in the app, an unpaid booking is reloaded: the server may have released it meanwhile.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _booking?.status == BookingStatus.pending) {
      _load();
    }
  }

  void _onHoldExpired() {
    setState(() => _holdOver = true);
    _load();
  }

  void _browseTrips() => Navigator.of(context).popUntil((route) => route.isFirst);

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final booking = await widget.auth.authorized((api, idToken) => api.fetchBooking(idToken, widget.bookingId));
      if (mounted) {
        setState(() => _booking = booking);
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _loadError = error);
      }
    }
  }

  Future<void> _cancel() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmAction(
      context,
      title: l10n.confirmCancelTitle,
      body: l10n.confirmCancelBody,
      confirmLabel: l10n.cancelBooking,
      keepLabel: l10n.keepBooking,
      icon: Icons.event_busy_outlined,
      color: AppColors.error,
    );
    if (!confirmed || !mounted || _cancelling) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _cancelling = true;
      _cancelFailure = null;
    });
    try {
      final booking = await widget.auth.authorized((api, idToken) => api.cancelBooking(idToken, widget.bookingId));
      if (!mounted) {
        return;
      }
      setState(() => _booking = booking);
      messenger.showSnackBar(SnackBar(content: Text(l10n.bookingCancelledMessage)));
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      final tooLate = error is ApiException && error.statusCode == 409;
      setState(() => _cancelFailure = tooLate ? l10n.cannotCancelAnymore : l10n.cancelFailed);
      if (tooLate) {
        await _load();
      }
    } finally {
      if (mounted) {
        setState(() => _cancelling = false);
      }
    }
  }

  /// Sends one simulated payment action. A 409 means the booking changed meanwhile, so it is reloaded.
  Future<void> _paymentAction(Future<Booking> Function(ApiClient api, String idToken) send, String done) async {
    if (_paymentBusy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _paymentBusy = true;
      _paymentFailure = null;
    });
    try {
      final booking = await widget.auth.authorized(send);
      if (!mounted) {
        return;
      }
      setState(() => _booking = booking);
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      final changed = error is ApiException && error.statusCode == 409;
      final expired = error is ApiException && error.detail == holdExpiredDetail;
      final onHold = error is ApiException && error.detail == tripSuspendedDetail;
      setState(() {
        _holdOver = _holdOver || expired;
        _paymentFailure = expired
            ? null
            : onHold
                ? l10n.completionOnHold
                : (changed ? l10n.escrowStateChanged : l10n.escrowActionFailed);
      });
      if (changed) {
        await _load();
      }
    } finally {
      if (mounted) {
        setState(() => _paymentBusy = false);
      }
    }
  }

  Future<void> _pay(Booking booking) async {
    final l10n = AppLocalizations.of(context);
    final amount = booking.payment?.amountSar ?? booking.totalPriceSar ?? 0;
    final confirmed = await confirmAction(
      context,
      title: l10n.payConfirmTitle,
      body: l10n.payConfirmBody(sar(amount, l10n)),
      confirmLabel: l10n.payConfirm,
      keepLabel: l10n.cancel,
      icon: Icons.lock_outline,
    );
    if (confirmed && mounted) {
      await _paymentAction((api, idToken) => api.payBooking(idToken, booking.id), l10n.paymentHeldMessage);
    }
  }

  Future<void> _confirmTrip(Booking booking) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmAction(
      context,
      title: l10n.confirmTripTitle,
      body: l10n.confirmTripBody,
      confirmLabel: l10n.confirmAndRelease,
      keepLabel: l10n.cancel,
      icon: Icons.task_alt,
      color: AppColors.success,
    );
    if (confirmed && mounted) {
      await _paymentAction(
        (api, idToken) => api.confirmTripCompletion(idToken, booking.id),
        l10n.paymentReleasedMessage,
      );
    }
  }

  Future<void> _dispute(Booking booking) async {
    final l10n = AppLocalizations.of(context);
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => ReasonDialog(
        title: l10n.disputeTitle,
        label: l10n.disputeLabel,
        confirmLabel: l10n.disputeSubmit,
        hint: l10n.disputeHint,
        maxLength: 500,
      ),
    );
    if (reason != null && mounted) {
      await _paymentAction((api, idToken) => api.disputeTrip(idToken, booking.id, reason), l10n.disputeSentMessage);
    }
  }

  /// Asks for 1-5 stars and sends them once (Issue #12). The server decides whether the trip can be rated.
  Future<void> _rate(Booking booking) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final stars = await showDialog<int>(context: context, builder: (context) => const _StarPickerDialog());
    if (stars == null || !mounted) {
      return;
    }
    try {
      final rated = await widget.auth.authorized((api, idToken) => api.rateBooking(idToken, booking.id, stars));
      if (mounted) {
        setState(() => _booking = rated);
        messenger.showSnackBar(SnackBar(content: Text(l10n.ratingThanks)));
      }
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.ratingFailed)));
      if (mounted) {
        await _load();
      }
    }
  }

  /// Opens the passenger form, then reloads the booking so its completion is current.
  Future<void> _openPassengers() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PassengerDetailsScreen(
          auth: widget.auth,
          onToggleLanguage: widget.onToggleLanguage,
          bookingId: widget.bookingId,
        ),
      ),
    );
    if (mounted) {
      await _load();
    }
  }

  void _openMyBookings() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => MyBookingsScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final booking = _booking;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.bookingDetailsTitle, overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.customer,
        builder: (context) => ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          children: [
            BookingPage(
              child: booking != null
                  ? _content(booking, l10n)
                  : _loadError == null
                      ? StatusMessage.loading(message: l10n.loadingBookings)
                      : StatusMessage(
                          icon: Icons.cloud_off_outlined,
                          title: l10n.bookingLoadFailed,
                          actionLabel: l10n.retry,
                          onAction: _load,
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(Booking booking, AppLocalizations l10n) {
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd(locale);
    final (_, statusColor) = bookingStatusStyle(booking.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.justCreated) ...[
          Semantics(
            liveRegion: true,
            child: InfoNote(
              message: '${l10n.bookingCreatedTitle}. ${l10n.bookingCreatedBody}',
              icon: Icons.check_circle_outline,
              color: AppColors.success,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // Only while the booking can still be cancelled: completed, cancelled and departed bookings show no warning.
        if (!booking.tripVerified && booking.canCancel) ...[
          InfoNote(message: l10n.tripNotVerifiedWarning, icon: Icons.warning_amber_rounded, color: AppColors.error),
          const SizedBox(height: AppSpacing.md),
        ],
        AdminSurface(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
                child: AspectRatio(aspectRatio: 3, child: TripImage(assetPath: booking.imageAsset)),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg - 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        BookingStatusPill(status: booking.status),
                        Text(l10n.bookingNumber(booking.id), style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md - 4),
                    Text(
                      booking.tripTitle,
                      style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(booking.localizedMarina(locale), style: textTheme.bodyLarge?.copyWith(color: AppColors.muted)),
                    const SizedBox(height: AppSpacing.md),
                    DetailRows(
                      rows: departureRows(
                        l10n: l10n,
                        bookingType: booking.bookingType,
                        departureAt: booking.departureAt,
                        returnAt: booking.returnAt,
                        seats: booking.seatCount,
                      ),
                    ),
                    Text(l10n.saudiTimeNote, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
                    const SizedBox(height: AppSpacing.md),
                    PriceBreakdown(
                      pricingUnit: booking.pricingUnit,
                      unitPrice: booking.unitPriceSar,
                      seats: booking.seatCount,
                      total: booking.totalPriceSar,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      booking.cancelledAt != null
                          ? l10n.cancelledOn(dateFormat.format(booking.cancelledAt!.toLocal()))
                          : l10n.bookedOn(dateFormat.format(booking.createdAt.toLocal())),
                      style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (booking.canEditPassengers || booking.passengersSubmitted > 0) ...[
          const SizedBox(height: AppSpacing.md),
          PassengerSummaryCard(booking: booking, onOpen: _openPassengers),
        ],
        if (booking.payment != null) ...[
          const SizedBox(height: AppSpacing.md),
          SimulatedPaymentCard(
            booking: booking,
            busy: _paymentBusy,
            failure: _paymentFailure,
            holdExpired: _holdOver || booking.holdExpired,
            onPay: () => _pay(booking),
            onConfirmTrip: () => _confirmTrip(booking),
            onDispute: () => _dispute(booking),
            onHoldExpired: _onHoldExpired,
            onBrowseTrips: _browseTrips,
          ),
        ],
        if (booking.canRate || booking.rating != null) ...[
          const SizedBox(height: AppSpacing.md),
          AdminSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  icon: Icons.star_outline_rounded,
                  title: booking.rating == null ? l10n.rateTrip : l10n.yourRating,
                  subtitle: booking.rating == null ? l10n.rateTripHint : null,
                ),
                const SizedBox(height: AppSpacing.md - 4),
                if (booking.rating != null) _Stars(count: booking.rating!),
                if (booking.canRate)
                  FilledButton.icon(
                    onPressed: () => _rate(booking),
                    icon: const Icon(Icons.star_rounded),
                    label: Text(l10n.rateTrip),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        InfoNote(
          message: booking.status.explanation(l10n),
          icon: bookingStatusStyle(booking.status).$1,
          color: statusColor,
        ),
        if (_cancelFailure != null) ...[
          const SizedBox(height: AppSpacing.md),
          FormErrorText(message: _cancelFailure!),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (widget.justCreated)
          FilledButton.icon(
            onPressed: _openMyBookings,
            style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
            icon: const Icon(Icons.confirmation_number_outlined),
            label: Text(l10n.viewMyBookings),
          ),
        if (booking.canCancel) ...[
          if (widget.justCreated) const SizedBox(height: AppSpacing.sm + 2),
          OutlinedButton.icon(
            onPressed: _cancelling ? null : _cancel,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: BorderSide(color: _cancelling ? AppColors.outline : AppColors.error),
            ),
            icon: _cancelling
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.event_busy_outlined),
            label: Text(l10n.cancelBooking),
          ),
        ],
      ],
    );
  }
}

/// The booking's simulated payment protection: its state, what it means for the customer, and the action the
/// server allows now (pay, confirm the trip or report a problem). Always labelled as a demo.
class SimulatedPaymentCard extends StatelessWidget {
  const SimulatedPaymentCard({
    super.key,
    required this.booking,
    required this.busy,
    required this.failure,
    required this.onPay,
    required this.onConfirmTrip,
    required this.onDispute,
    this.holdExpired = false,
    this.onHoldExpired,
    this.onBrowseTrips,
  });

  final Booking booking;
  final bool busy;
  final String? failure;
  final VoidCallback onPay;
  final VoidCallback onConfirmTrip;
  final VoidCallback onDispute;

  /// The unpaid booking's time to pay has run out: payment is disabled and the customer is sent back to the trips.
  final bool holdExpired;
  final VoidCallback? onHoldExpired;
  final VoidCallback? onBrowseTrips;

  String _explanation(SimulatedPayment payment, AppLocalizations l10n) => switch (payment.status) {
        PaymentStatus.pending => l10n.paymentPendingHint,
        PaymentStatus.held when payment.disputed => l10n.paymentDisputedHint,
        PaymentStatus.held when payment.ownerConfirmed => l10n.paymentOwnerConfirmedHint,
        PaymentStatus.held when booking.canDispute => l10n.paymentAwaitingOwnerHint,
        PaymentStatus.held => l10n.paymentHeldHint,
        PaymentStatus.released => l10n.paymentReleasedHint,
        PaymentStatus.refunded => l10n.paymentRefundedHint,
        PaymentStatus.cancelled => l10n.paymentCancelledHint,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final payment = booking.payment!;
    final (_, color) = paymentStatusStyle(payment.status);
    final tripEnds = payment.tripEndsAt;
    final waitingForTripEnd = payment.status == PaymentStatus.held && !payment.disputed && !booking.canDispute;
    return AdminSurface(
      accent: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(icon: Icons.shield_outlined, title: l10n.paymentProtectionTitle),
          const SizedBox(height: AppSpacing.md - 4),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const DemoBadge(),
              PaymentStatusPill(status: payment.status),
              if (payment.amountSar != null)
                Text(
                  l10n.paymentAmountLabel(sar(payment.amountSar!, l10n)),
                  style: textTheme.titleSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md - 4),
          InfoNote(
            message: _explanation(payment, l10n),
            color: color,
          ),
          if (payment.status == PaymentStatus.pending && !booking.passengersComplete && booking.canEditPassengers) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.paymentNeedsPassengers, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
          ],
          if (waitingForTripEnd && tripEnds != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.paymentAfterTripHint('${formatSaudiDay(tripEnds, l10n)} · ${formatSaudiTime(tripEnds, l10n)}'),
              style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
          ],
          if (booking.completionOnHold && failure == null) ...[
            const SizedBox(height: AppSpacing.sm),
            InfoNote(message: l10n.completionOnHold, icon: Icons.pause_circle_outline, color: AppColors.gold),
          ],
          if (failure != null) ...[
            const SizedBox(height: AppSpacing.sm),
            FormErrorText(message: failure!),
          ],
          if (holdExpired) ...[
            const SizedBox(height: AppSpacing.md),
            InfoNote(message: l10n.holdExpiredMessage, icon: Icons.timer_off_outlined, color: AppColors.error),
            if (onBrowseTrips != null) ...[
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: onBrowseTrips,
                icon: const Icon(Icons.travel_explore),
                label: Text(l10n.browseTrips),
              ),
            ],
          ] else if (payment.status == PaymentStatus.pending && booking.holdLeft != null) ...[
            const SizedBox(height: AppSpacing.md),
            // Keyed by the booking, so every booking received from the server starts the count from its own time.
            HoldCountdown(key: ObjectKey(booking), left: booking.holdLeft!, onExpired: onHoldExpired ?? () {}),
          ],
          if (booking.canPay) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: busy || holdExpired ? null : onPay,
              style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
              icon: const Icon(Icons.lock_outline),
              label: Text(l10n.payNow),
            ),
          ],
          if (booking.canConfirmCompletion) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: busy ? null : onConfirmTrip,
              style: FilledButton.styleFrom(backgroundColor: AppColors.success),
              icon: const Icon(Icons.task_alt),
              label: Text(l10n.confirmTripCompleted),
            ),
          ],
          if (booking.canDispute) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: busy ? null : onDispute,
              icon: const Icon(Icons.report_outlined),
              label: Text(l10n.reportProblem),
            ),
          ],
        ],
      ),
    );
  }
}

/// How many passengers' details are added, with the way to add, edit or view them.
class PassengerSummaryCard extends StatelessWidget {
  const PassengerSummaryCard({super.key, required this.booking, required this.onOpen});

  final Booking booking;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final complete = booking.passengersComplete;
    final remaining = complete ? 0 : booking.seatCount - booking.passengersSubmitted;
    final (label, icon) = !booking.canEditPassengers
        ? (l10n.viewPassengerDetails, Icons.visibility_outlined)
        : booking.passengersSubmitted == 0
            ? (l10n.addPassengerDetails, Icons.person_add_alt_1_outlined)
            : (l10n.editPassengerDetails, Icons.edit_outlined);
    return AdminSurface(
      accent: booking.canEditPassengers && !complete ? AppColors.gold : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            icon: Icons.badge_outlined,
            title: l10n.passengerDetailsTitle,
            subtitle: l10n.passengersProgress(booking.passengersSubmitted, booking.seatCount),
          ),
          const SizedBox(height: AppSpacing.md - 4),
          ProgressTrack(
            value: booking.seatCount == 0 ? 0 : booking.passengersSubmitted / booking.seatCount,
            color: complete ? AppColors.success : AppColors.teal,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.passengersRemaining(remaining),
            style: textTheme.titleSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
          ),
          if (booking.canEditPassengers && !complete) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.passengersNeededHint, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
          ],
          const SizedBox(height: AppSpacing.md),
          FilledButton.tonalIcon(onPressed: onOpen, icon: Icon(icon), label: Text(label)),
        ],
      ),
    );
  }
}

const _maxStars = 5;

/// [count] filled stars out of five, read out as one label.
class _Stars extends StatelessWidget {
  const _Stars({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context).starsOutOfFive(count),
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var star = 1; star <= _maxStars; star++)
              Icon(star <= count ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.gold, size: 32),
          ],
        ),
      ),
    );
  }
}

/// Picks 1-5 stars; returns the choice, or null when dismissed.
class _StarPickerDialog extends StatefulWidget {
  const _StarPickerDialog();

  @override
  State<_StarPickerDialog> createState() => _StarPickerDialogState();
}

class _StarPickerDialogState extends State<_StarPickerDialog> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.rateTrip, textAlign: TextAlign.center),
      content: Wrap(
        alignment: WrapAlignment.center,
        children: [
          for (var star = 1; star <= _maxStars; star++)
            IconButton(
              tooltip: l10n.starsOutOfFive(star),
              iconSize: 36,
              color: AppColors.gold,
              icon: Icon(star <= _selected ? Icons.star_rounded : Icons.star_outline_rounded),
              onPressed: () => setState(() => _selected = star),
            ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: _selected == 0 ? null : () => Navigator.of(context).pop(_selected),
          child: Text(l10n.submitRating),
        ),
      ],
    );
  }
}
