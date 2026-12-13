import 'package:intl/intl.dart' show NumberFormat;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/formatters.dart';
import '../l10n/listing_messages.dart';
import '../models/trip.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/booking_panel.dart';
import '../widgets/centered_content.dart';
import '../widgets/icon_label.dart';
import '../widgets/language_button.dart';
import '../widgets/marina_location_card.dart';
import '../widgets/status_message.dart';
import '../widgets/trip_card.dart';
import '../widgets/trip_image.dart';
import '../widgets/weather_card.dart';

class TripDetailsScreen extends StatefulWidget {
  const TripDetailsScreen({
    super.key,
    required this.trip,
    required this.apiClient,
    required this.auth,
    required this.onToggleLanguage,
  });

  final Trip trip;
  final ApiClient apiClient;
  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends State<TripDetailsScreen> {
  late Future<TripDetails> _details = widget.apiClient.fetchTrip(widget.trip.id);

  /// The departure date chosen in the booking panel, which the weather card follows.
  final _departureDate = ValueNotifier<DateTime?>(null);

  @override
  void dispose() {
    _departureDate.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _details = widget.apiClient.fetchTrip(widget.trip.id);
    });
  }

  Future<void> _share(String link) async {
    final copied = AppLocalizations.of(context).tripLinkCopied;
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(copied)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.trip.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (widget.apiClient.tripLink(widget.trip.id) case final link?)
            IconButton(tooltip: l10n.shareTrip, icon: const Icon(Icons.share_outlined), onPressed: () => _share(link)),
          LanguageButton(onPressed: widget.onToggleLanguage),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: CenteredContent(
          child: FutureBuilder<TripDetails>(
            future: _details,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return StatusMessage.loading(message: l10n.loadingTrips);
              }
              if (snapshot.hasError) {
                return StatusMessage(
                  icon: Icons.cloud_off_outlined,
                  title: l10n.tripLoadFailed,
                  message: l10n.tripsLoadFailedHint,
                  actionLabel: l10n.retry,
                  onAction: _reload,
                );
              }
              final trip = snapshot.requireData;
              return _TripDetailsContent(
                trip: trip,
                booking: BookingPanel(
                  trip: trip,
                  apiClient: widget.apiClient,
                  auth: widget.auth,
                  onToggleLanguage: widget.onToggleLanguage,
                  onDateChanged: (date) => _departureDate.value = date,
                ),
                weather: WeatherCard(tripId: trip.id, apiClient: widget.apiClient, date: _departureDate),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TripDetailsContent extends StatelessWidget {
  const _TripDetailsContent({required this.trip, required this.booking, required this.weather});

  final TripDetails trip;
  final Widget booking;
  final Widget weather;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final description = trip.description;

    final image = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(aspectRatio: 3 / 2, child: TripImage(assetPath: trip.imageAsset)),
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            TripBadge(label: trip.category.label(l10n)),
            if (trip.isShowcase) TripBadge(label: l10n.showcaseBadge, color: AppColors.gold),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          trip.title,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.xs),
        IconLabel(icon: Icons.place_outlined, text: trip.localizedMarina(locale)),
      ],
    );
    final about = description == null && trip.amenities.isEmpty
        ? null
        : _SectionCard(
            title: l10n.aboutTrip,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (description != null) Text(description),
                if (trip.amenities.isNotEmpty) ...[
                  if (description != null) const SizedBox(height: AppSpacing.md),
                  AmenityList(amenities: trip.amenities),
                ],
              ],
            ),
          );
    final boat = trip.boatDetails == null
        ? null
        : _SectionCard(title: l10n.boatDetailsTitle, child: Text(trip.boatDetails!));
    final facts = _TripFactsCard(trip: trip);
    final location = MarinaLocationCard(
      marinaName: trip.localizedMarina(locale),
      mapsUrl: trip.marinaMapsUrl,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.desktop) {
          // On phones the booking comes right after the key facts, before the longer descriptions.
          return _Sections(
            children: [
              image, heading, facts, booking, if (about != null) about, weather, if (boat != null) boat, location,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: _Sections(
                children: [image, heading, if (about != null) about, weather, if (boat != null) boat],
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(flex: 2, child: _Sections(children: [booking, facts, location])),
          ],
        );
      },
    );
  }
}

class _Sections extends StatelessWidget {
  const _Sections({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.md),
          child,
        ],
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            child,
          ],
        ),
      ),
    );
  }
}

class _TripFactsCard extends StatelessWidget {
  const _TripFactsCard({required this.trip});

  final TripDetails trip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final facts = [
      (Icons.payments_outlined, l10n.priceLabel, priceWithUnit(trip.priceSar, trip.bookingType, l10n)),
      if (trip.bookingType != null) (Icons.groups_outlined, l10n.bookingTypeLabel, trip.bookingType!.label(l10n)),
      (Icons.people_outline, l10n.capacityLabel, l10n.passengers(trip.capacity)),
      (Icons.login, l10n.startTimeLabel, formatTime(trip.startTime, l10n)),
      (Icons.logout, l10n.endTimeLabel, formatTime(trip.endTime, l10n)),
      (Icons.timelapse, l10n.durationLabel, formatDuration(l10n, trip.durationMinutes)),
      (Icons.storefront_outlined, l10n.operatorLabel, trip.localizedOperator(locale)),
      (
        Icons.star_rounded,
        l10n.operatorRatingLabel,
        trip.operatorRatingAverage == null
            ? l10n.operatorNoRatings
            : l10n.operatorRating(
                NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: 1).format(trip.operatorRatingAverage),
                trip.operatorRatingCount,
              ),
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (icon, label, value) in facts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  children: [
                    Icon(icon, color: AppColors.ocean),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: Text(label, style: textTheme.bodyMedium)),
                    Flexible(
                      child: Text(value, textAlign: TextAlign.end, style: textTheme.titleSmall),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              trip.isShowcase ? l10n.scheduleNote : l10n.saudiTimeNote,
              style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// The trip ID of a shared link's route (`/trips/<id>`, see [ApiClient.tripLink]), or null for any other route.
int? sharedTripId(String route) {
  final match = RegExp(r'^/trips/(\d{1,18})$').firstMatch(route);
  return match == null ? null : int.tryParse(match.group(1)!);
}

/// Opens a shared trip link. The trip is loaded like any trip customers browse (`GET /trips/{id}`), so a link
/// to an unpublished, suspended or unknown trip shows that it is not available; any other failure can be retried.
class SharedTripScreen extends StatefulWidget {
  const SharedTripScreen({
    super.key,
    required this.tripId,
    required this.apiClient,
    required this.auth,
    required this.onToggleLanguage,
  });

  final int tripId;
  final ApiClient apiClient;
  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<SharedTripScreen> createState() => _SharedTripScreenState();
}

class _SharedTripScreenState extends State<SharedTripScreen> {
  late Future<TripDetails> _trip = widget.apiClient.fetchTrip(widget.tripId);

  void _reload() {
    setState(() {
      _trip = widget.apiClient.fetchTrip(widget.tripId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<TripDetails>(
      future: _trip,
      builder: (context, snapshot) => snapshot.hasData
          ? TripDetailsScreen(
              trip: snapshot.data!,
              apiClient: widget.apiClient,
              auth: widget.auth,
              onToggleLanguage: widget.onToggleLanguage,
            )
          : Scaffold(
              appBar: AppBar(actions: [LanguageButton(onPressed: widget.onToggleLanguage)]),
              body: CenteredContent(
                child: switch (snapshot.error) {
                  _ when snapshot.connectionState != ConnectionState.done =>
                    StatusMessage.loading(message: l10n.loadingTrips),
                  ApiException(statusCode: 404) =>
                    StatusMessage(icon: Icons.link_off, title: l10n.sharedTripUnavailable),
                  _ => StatusMessage(
                      icon: Icons.cloud_off_outlined,
                      title: l10n.tripLoadFailed,
                      message: l10n.tripsLoadFailedHint,
                      actionLabel: l10n.retry,
                      onAction: _reload,
                    ),
                },
              ),
            ),
    );
  }
}
