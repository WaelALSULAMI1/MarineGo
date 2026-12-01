import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/booking_messages.dart';
import '../models/passenger.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/booking_widgets.dart';
import '../widgets/centered_content.dart';
import '../widgets/language_button.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';

/// The boat owner's read-only passenger list for one of their listings: upcoming departures, each booking on
/// them, and the passengers whose details were added. Missing details are counted, never filled in.
class OwnerManifestScreen extends StatefulWidget {
  const OwnerManifestScreen({
    super.key,
    required this.auth,
    required this.onToggleLanguage,
    required this.listingId,
  });

  final AuthController auth;
  final VoidCallback onToggleLanguage;
  final int listingId;

  @override
  State<OwnerManifestScreen> createState() => _OwnerManifestScreenState();
}

class _OwnerManifestScreenState extends State<OwnerManifestScreen> {
  PassengerManifest? _manifest;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loadError = null;
      _manifest = null;
    });
    try {
      final manifest = await widget.auth.authorized((api, idToken) => api.fetchManifest(idToken, widget.listingId));
      if (mounted) {
        setState(() => _manifest = manifest);
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _loadError = error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final manifest = _manifest;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.passengerListTitle, overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.boatOwner,
        builder: (context) => RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            children: [
              CenteredContent(
                child: manifest != null
                    ? _content(manifest, l10n)
                    : _loadError == null
                        ? StatusMessage.loading(message: l10n.loadingManifest)
                        : StatusMessage(
                            icon: Icons.cloud_off_outlined,
                            title: l10n.manifestLoadFailed,
                            actionLabel: l10n.retry,
                            onAction: _load,
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(PassengerManifest manifest, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          icon: Icons.assignment_ind_outlined,
          title: manifest.localizedTitle(l10n.localeName),
          subtitle: l10n.manifestIntro,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (manifest.departures.isEmpty)
          StatusMessage(
            icon: Icons.event_available_outlined,
            title: l10n.manifestEmptyTitle,
            message: l10n.manifestEmptyBody,
          )
        else
          for (final departure in manifest.departures) ...[
            _DepartureCard(departure: departure),
            const SizedBox(height: AppSpacing.md),
          ],
      ],
    );
  }
}

class _DepartureCard extends StatelessWidget {
  const _DepartureCard({required this.departure});

  final ManifestDeparture departure;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AdminSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Icons.event_outlined, color: AppColors.teal, size: 22),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    '${formatSaudiDay(departure.departureAt, l10n)} · ${formatSaudiTime(departure.departureAt, l10n)}',
                    style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.manifestDepartureSummary(departure.reserved, departure.submitted),
            style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.sm),
          ProgressTrack(
            value: departure.reserved == 0 ? 0 : departure.submitted / departure.reserved,
            color: departure.complete ? AppColors.success : AppColors.teal,
          ),
          for (final booking in departure.bookings) ...[
            const Divider(height: AppSpacing.lg + 4),
            _BookingPassengers(booking: booking),
          ],
        ],
      ),
    );
  }
}

class _BookingPassengers extends StatelessWidget {
  const _BookingPassengers({required this.booking});

  final ManifestBooking booking;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.bookingNumber(booking.bookingId),
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
            ),
            Text(
              '${booking.bookingType.label(l10n)} · ${l10n.passengers(booking.seatCount)}',
              style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs + 2),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            BookingStatusPill(status: booking.status),
            booking.complete
                ? StatusPill(label: l10n.detailsComplete, icon: Icons.check_circle_outline, color: AppColors.success)
                : StatusPill(label: l10n.detailsIncomplete, icon: Icons.pending_outlined, color: AppColors.gold),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final (index, passenger) in booking.passengers.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: Text('${index + 1}.', style: textTheme.bodyLarge?.copyWith(color: AppColors.muted)),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(passenger.fullName, style: textTheme.bodyLarge?.copyWith(color: AppColors.ink)),
                      Text(
                        l10n.idEndingWith(passenger.idNumberLast4),
                        style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (booking.missing > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Row(
              children: [
                const Icon(Icons.person_off_outlined, size: 18, color: AppColors.gold),
                const SizedBox(width: AppSpacing.xs + 2),
                Expanded(
                  child: Text(
                    l10n.manifestMissing(booking.missing),
                    style: textTheme.bodyMedium?.copyWith(color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
