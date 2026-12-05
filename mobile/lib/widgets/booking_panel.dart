import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/booking_messages.dart';
import '../models/booking.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../screens/account_screen.dart';
import '../screens/booking_confirm_screen.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import 'admin_ui.dart';
import 'booking_widgets.dart';
import 'notice_banner.dart';

/// Date, party size, live availability and price for one trip, and the way into the booking.
/// What is shown here is informative: the server checks availability again when the booking is made.
class BookingPanel extends StatelessWidget {
  const BookingPanel({
    super.key,
    required this.trip,
    required this.apiClient,
    required this.auth,
    required this.onToggleLanguage,
    this.onDateChanged,
  });

  final TripDetails trip;
  final ApiClient apiClient;
  final AuthController auth;
  final VoidCallback onToggleLanguage;

  /// Called with the departure date whose availability is shown, each time it is loaded.
  final ValueChanged<DateTime>? onDateChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!trip.isBookable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NoticeBanner(message: trip.isShowcase ? l10n.showcaseTripNotice : l10n.tripNotBookable),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: null,
            icon: const Icon(Icons.event_busy_outlined),
            label: Text(l10n.bookingUnavailable),
          ),
        ],
      );
    }
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final role = auth.profile?.role;
        if (role == UserRole.boatOwner || role == UserRole.administrator) {
          return InfoNote(message: l10n.customersOnlyBooking);
        }
        return _BookingForm(
          trip: trip,
          apiClient: apiClient,
          auth: auth,
          onToggleLanguage: onToggleLanguage,
          onDateChanged: onDateChanged,
        );
      },
    );
  }
}

class _BookingForm extends StatefulWidget {
  const _BookingForm({
    required this.trip,
    required this.apiClient,
    required this.auth,
    required this.onToggleLanguage,
    required this.onDateChanged,
  });

  final TripDetails trip;
  final ApiClient apiClient;
  final AuthController auth;
  final VoidCallback onToggleLanguage;
  final ValueChanged<DateTime>? onDateChanged;

  @override
  State<_BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<_BookingForm> {
  DateTime? _date;
  int _seats = 1;
  DepartureAvailability? _availability;
  Object? _error;
  bool _loading = true;
  int _requestNumber = 0;

  TripDetails get _trip => widget.trip;

  bool get _isCharter => _trip.bookingType == BookingType.fullCharter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Fetches availability and price. Only the answer to the latest request is shown.
  Future<void> _load() async {
    final number = ++_requestNumber;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final availability = await widget.apiClient.fetchAvailability(_trip.id, date: _date, seats: _seats);
      if (!mounted || number != _requestNumber) {
        return;
      }
      setState(() {
        _availability = availability;
        _date = availability.date;
        _loading = false;
      });
      widget.onDateChanged?.call(availability.date);
    } on Exception catch (error) {
      if (!mounted || number != _requestNumber) {
        return;
      }
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final availability = _availability;
    if (availability == null) {
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? availability.bookableFrom,
      firstDate: availability.bookableFrom,
      lastDate: availability.bookableUntil,
      helpText: AppLocalizations.of(context).departureDateLabel,
    );
    if (picked != null && picked != _date) {
      _date = picked;
      await _load();
    }
  }

  void _setSeats(int seats) {
    _seats = seats;
    _load();
  }

  Future<void> _continue() async {
    final availability = _availability;
    if (availability == null) {
      return;
    }
    if (widget.auth.profile?.role != UserRole.customer) {
      // Guests sign in first and come back here, keeping the chosen date and party size.
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (context) => AccountScreen(
            auth: widget.auth,
            onToggleLanguage: widget.onToggleLanguage,
            returnToCaller: true,
          ),
        ),
      );
      if (!mounted || widget.auth.profile?.role != UserRole.customer) {
        return;
      }
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => BookingConfirmScreen(
          trip: _trip,
          availability: availability,
          draft: BookingDraft(
            tripId: _trip.id,
            departureDate: availability.date,
            seatCount: _seats,
            bookingType: availability.bookingType,
          ),
          auth: widget.auth,
          onToggleLanguage: widget.onToggleLanguage,
        ),
      ),
    );
    // Seats may have changed while the customer was away, whatever happened there.
    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final availability = _availability;
    if (availability == null) {
      return AdminSurface(
        child: _error == null
            ? Row(
                children: [
                  const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: Text(l10n.loadingTrips)),
                ],
              )
            : _LoadError(onRetry: _load),
      );
    }
    final quote = availability.quote;
    final maxSeats = availability.available ? availability.maxPartySize : availability.capacity;
    final canContinue = !_loading && _error == null && quote != null && quote.canBook;
    final signedIn = widget.auth.profile?.role == UserRole.customer;
    return AdminSurface(
      accent: AppColors.teal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(icon: Icons.event_available_outlined, title: l10n.bookTitle),
          const SizedBox(height: AppSpacing.md),
          _Labelled(
            label: l10n.departureDateLabel,
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  formatDay(availability.date, l10n),
                  style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _pickDate,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44)),
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(l10n.changeDate),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${formatSaudiTime(availability.departureAt, l10n)} – ${formatSaudiTime(availability.returnAt, l10n)}'
            ' · ${l10n.saudiTimeNote}',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
          ),
          const Divider(height: AppSpacing.xl),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _isCharter ? l10n.partySizeLabel : l10n.seatsLabel,
                      style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    Text(
                      _isCharter ? l10n.partySizeHint(availability.capacity) : l10n.seatsHint,
                      style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              SeatStepper(
                label: _isCharter ? l10n.partySizeLabel : l10n.seatsLabel,
                value: _seats,
                min: 1,
                max: maxSeats < 1 ? 1 : maxSeats,
                onChanged: _loading || !availability.available ? null : _setSeats,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _AvailabilityLine(availability: availability, quote: quote),
          const SizedBox(height: AppSpacing.md),
          if (quote != null)
            PriceBreakdown(
              pricingUnit: availability.pricingUnit,
              unitPrice: availability.unitPriceSar,
              seats: quote.seatCount,
              total: quote.totalPriceSar,
            ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            _LoadError(onRetry: _load),
          ],
          const SizedBox(height: AppSpacing.lg - 4),
          FilledButton.icon(
            onPressed: canContinue ? _continue : null,
            style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
            icon: _loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Icon(signedIn ? Icons.arrow_forward : Icons.login),
            label: Text(signedIn ? l10n.continueBooking : l10n.signInToBook),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            signedIn ? l10n.availabilityRecheckNote : l10n.signInToBookHint,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _Labelled extends StatelessWidget {
  const _Labelled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
        const SizedBox(height: AppSpacing.xs),
        child,
      ],
    );
  }
}

class _AvailabilityLine extends StatelessWidget {
  const _AvailabilityLine({required this.availability, required this.quote});

  final DepartureAvailability availability;
  final Quote? quote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fits = availability.available && (quote?.canBook ?? true);
    final String message;
    if (!availability.available) {
      message = '${availability.unavailableReason?.label(l10n) ?? l10n.departureSoldOut} ${l10n.tryAnotherDate}';
    } else if (!fits) {
      message = '${l10n.departureNotEnoughSeats} ${l10n.seatsLeft(availability.remainingSeats)}';
    } else if (availability.bookingType == BookingType.fullCharter) {
      message = l10n.boatAvailable;
    } else {
      message = l10n.seatsLeft(availability.remainingSeats);
    }
    return Semantics(
      liveRegion: true,
      child: InfoNote(
        message: message,
        icon: fits ? Icons.event_seat_outlined : Icons.event_busy_outlined,
        color: fits ? AppColors.success : AppColors.error,
        background: fits ? AppColors.successSoft : AppColors.errorSoft,
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        const Icon(Icons.cloud_off_outlined, color: AppColors.error),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(l10n.availabilityLoadFailed)),
        TextButton(onPressed: onRetry, child: Text(l10n.retry)),
      ],
    );
  }
}
