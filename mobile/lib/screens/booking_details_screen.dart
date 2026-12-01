import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/booking.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/auth_fields.dart';
import '../widgets/booking_widgets.dart';
import '../widgets/language_button.dart';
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

class _BookingDetailsScreenState extends State<BookingDetailsScreen> {
  late Booking? _booking = widget.initial;
  Object? _loadError;
  bool _cancelling = false;
  String? _cancelFailure;

  @override
  void initState() {
    super.initState();
    if (_booking == null) {
      _load();
    }
  }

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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.event_busy_outlined, color: AppColors.error, size: 32),
        title: Text(l10n.confirmCancelTitle, textAlign: TextAlign.center),
        content: Text(l10n.confirmCancelBody, textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
            child: Text(l10n.keepBooking),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: const Size(120, 48)),
            child: Text(l10n.cancelBooking),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _cancelling) {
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
              background: AppColors.successSoft,
            ),
          ),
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
                      booking.localizedTitle(locale),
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
        const SizedBox(height: AppSpacing.md),
        InfoNote(
          message: booking.status.explanation(l10n),
          icon: bookingStatusStyle(booking.status).$1,
          color: statusColor,
          background: statusColor.withValues(alpha: 0.08),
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
