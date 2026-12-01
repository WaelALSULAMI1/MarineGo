import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/booking_messages.dart';
import '../models/booking.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/booking_widgets.dart';
import '../widgets/language_button.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';
import '../widgets/trip_image.dart';
import 'booking_details_screen.dart';

/// The signed-in customer's bookings: upcoming ones first, then past and cancelled ones.
class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key, required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  late Future<List<Booking>> _bookings = _loadBookings();

  /// Marked as handled at once: a failure before the next frame must not count as an uncaught error.
  Future<List<Booking>> _loadBookings() =>
      widget.auth.authorized((api, idToken) => api.fetchBookings(idToken))..ignore();

  void _reload() {
    setState(() {
      _bookings = _loadBookings();
    });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await _bookings;
    } on Object {
      // Shown by the FutureBuilder.
    }
  }

  Future<void> _open(Booking booking) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => BookingDetailsScreen(
          auth: widget.auth,
          onToggleLanguage: widget.onToggleLanguage,
          bookingId: booking.id,
          initial: booking,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.myBookings, overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.customer,
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            children: [
              BookingPage(
                child: FutureBuilder<List<Booking>>(
                  future: _bookings,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return StatusMessage.loading(message: l10n.loadingBookings);
                    }
                    if (snapshot.hasError) {
                      return StatusMessage(
                        icon: Icons.cloud_off_outlined,
                        title: l10n.bookingsLoadFailed,
                        actionLabel: l10n.retry,
                        onAction: _reload,
                      );
                    }
                    final bookings = snapshot.requireData;
                    if (bookings.isEmpty) {
                      return StatusMessage(
                        icon: Icons.sailing_outlined,
                        title: l10n.myBookingsEmpty,
                        message: l10n.myBookingsEmptyHint,
                        actionLabel: l10n.browseTrips,
                        onAction: () => Navigator.of(context).popUntil((route) => route.isFirst),
                      );
                    }
                    final now = DateTime.now();
                    // Soonest upcoming departure first; history keeps the latest first, as the server sends it.
                    final upcoming = bookings.where((booking) => booking.isUpcoming(now)).toList()
                      ..sort((a, b) => a.departureAt.compareTo(b.departureAt));
                    final past = bookings.where((booking) => !booking.isUpcoming(now)).toList();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (title, group) in [(l10n.upcomingBookings, upcoming), (l10n.pastBookings, past)])
                          if (group.isNotEmpty) ...[
                            SectionHeader(
                              title: title,
                              trailing: StatusPill(
                                label: '${group.length}',
                                icon: Icons.confirmation_number_outlined,
                                color: AppColors.navyLight,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md - 4),
                            for (final booking in group) ...[
                              BookingTile(booking: booking, onTap: () => _open(booking)),
                              const SizedBox(height: AppSpacing.md - 4),
                            ],
                            const SizedBox(height: AppSpacing.md),
                          ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BookingTile extends StatelessWidget {
  const BookingTile({super.key, required this.booking, required this.onTap});

  final Booking booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final total = booking.totalPriceSar;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md - 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: SizedBox.square(dimension: 72, child: TripImage(assetPath: booking.imageAsset)),
              ),
              const SizedBox(width: AppSpacing.md - 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookingStatusPill(status: booking.status),
                    const SizedBox(height: AppSpacing.sm - 2),
                    Text(
                      booking.localizedTitle(locale),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatSaudiDay(booking.departureAt, l10n)} · ${formatSaudiTime(booking.departureAt, l10n)}',
                      style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        l10n.passengers(booking.seatCount),
                        if (total != null) sar(total, l10n),
                      ].join(' · '),
                      style: textTheme.bodyMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
                    ),
                    if (booking.canEditPassengers) ...[
                      const SizedBox(height: AppSpacing.xs),
                      _PassengerProgress(booking: booking),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Details added: 1 of 2", green once every passenger's details are in.
class _PassengerProgress extends StatelessWidget {
  const _PassengerProgress({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final complete = booking.passengersComplete;
    final color = complete ? AppColors.success : AppColors.gold;
    return Row(
      children: [
        Icon(complete ? Icons.check_circle_outline : Icons.badge_outlined, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            l10n.passengersProgress(booking.passengersSubmitted, booking.seatCount),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
