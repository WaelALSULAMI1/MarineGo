import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/booking_messages.dart';
import '../models/booking.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/auth_fields.dart';
import '../widgets/booking_widgets.dart';
import '../widgets/language_button.dart';
import '../widgets/role_gate.dart';
import 'booking_details_screen.dart';

/// The last step before booking: what will be reserved, the price, and what confirming means.
class BookingConfirmScreen extends StatefulWidget {
  const BookingConfirmScreen({
    super.key,
    required this.trip,
    required this.availability,
    required this.draft,
    required this.auth,
    required this.onToggleLanguage,
  });

  final Trip trip;
  final DepartureAvailability availability;

  /// Carries the request ID. Retrying sends the same ID, so a booking whose response was lost is returned
  /// by the server instead of being made twice.
  final BookingDraft draft;
  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<BookingConfirmScreen> createState() => _BookingConfirmScreenState();
}

class _BookingConfirmScreenState extends State<BookingConfirmScreen> {
  bool _busy = false;
  BookingFailure? _failure;

  Future<void> _confirm() async {
    if (_busy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final booking = await widget.auth.authorized((api, idToken) => api.createBooking(idToken, widget.draft));
      if (!mounted) {
        return;
      }
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (context) => BookingDetailsScreen(
            auth: widget.auth,
            onToggleLanguage: widget.onToggleLanguage,
            bookingId: booking.id,
            initial: booking,
            justCreated: true,
          ),
        ),
      );
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _failure = bookingFailure(error, l10n);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final availability = widget.availability;
    final quote = availability.quote;
    final failure = _failure;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.confirmBookingTitle, overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.customer,
        builder: (context) => ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          children: [
            BookingPage(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AdminSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.trip.localizedTitle(locale),
                          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          widget.trip.localizedMarina(locale),
                          style: textTheme.bodyLarge?.copyWith(color: AppColors.muted),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DetailRows(
                          rows: departureRows(
                            l10n: l10n,
                            bookingType: availability.bookingType,
                            departureAt: availability.departureAt,
                            returnAt: availability.returnAt,
                            seats: widget.draft.seatCount,
                          ),
                        ),
                        Text(l10n.saudiTimeNote, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
                        const SizedBox(height: AppSpacing.md),
                        PriceBreakdown(
                          pricingUnit: availability.pricingUnit,
                          unitPrice: availability.unitPriceSar,
                          seats: widget.draft.seatCount,
                          total: quote?.totalPriceSar,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  InfoNote(message: l10n.bookingNoPaymentNote, icon: Icons.shield_outlined),
                  const SizedBox(height: AppSpacing.lg),
                  if (failure != null) ...[
                    FormErrorText(message: failure.message),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (failure != null && failure.unavailable)
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: Text(l10n.chooseAnotherDate),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _busy ? null : _confirm,
                      style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(failure != null && failure.retryable ? Icons.refresh : Icons.check_circle_outline),
                      label: Text(
                        _busy
                            ? l10n.bookingSubmitting
                            : (failure != null && failure.retryable ? l10n.retry : l10n.confirmBookingButton),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
