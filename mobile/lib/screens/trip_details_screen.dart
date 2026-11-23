import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/formatters.dart';
import '../l10n/listing_messages.dart';
import '../models/trip.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/centered_content.dart';
import '../widgets/icon_label.dart';
import '../widgets/language_button.dart';
import '../widgets/marina_location_card.dart';
import '../widgets/notice_banner.dart';
import '../widgets/status_message.dart';
import '../widgets/trip_card.dart';
import '../widgets/trip_image.dart';

class TripDetailsScreen extends StatefulWidget {
  const TripDetailsScreen({
    super.key,
    required this.trip,
    required this.apiClient,
    required this.onToggleLanguage,
  });

  final Trip trip;
  final ApiClient apiClient;
  final VoidCallback onToggleLanguage;

  @override
  State<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends State<TripDetailsScreen> {
  late Future<TripDetails> _details = widget.apiClient.fetchTrip(widget.trip.id);

  void _reload() {
    setState(() {
      _details = widget.apiClient.fetchTrip(widget.trip.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.trip.localizedTitle(l10n.localeName), overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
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
              return _TripDetailsContent(trip: snapshot.requireData);
            },
          ),
        ),
      ),
    );
  }
}

class _TripDetailsContent extends StatelessWidget {
  const _TripDetailsContent({required this.trip});

  final TripDetails trip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final description = trip.localizedDescription(locale);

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
          trip.localizedTitle(locale),
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.xs),
        IconLabel(icon: Icons.place_outlined, text: trip.localizedMarina(locale)),
      ],
    );
    final about = description == null
        ? null
        : _SectionCard(title: l10n.aboutTrip, child: Text(description));
    final boat = trip.boatDetails == null
        ? null
        : _SectionCard(title: l10n.boatDetailsTitle, child: Text(trip.boatDetails!));
    final facts = _TripFactsCard(trip: trip);
    const weather = _WeatherPlaceholderCard();
    final location = MarinaLocationCard(
      marinaName: trip.localizedMarina(locale),
      mapsUrl: trip.marinaMapsUrl,
    );
    final booking = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (trip.isShowcase) ...[
          NoticeBanner(message: l10n.showcaseTripNotice),
          const SizedBox(height: AppSpacing.md),
        ],
        FilledButton.icon(
          onPressed: null,
          icon: const Icon(Icons.lock_clock_outlined),
          label: Text(l10n.bookingUnavailable),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          l10n.bookingUnavailableHint,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.desktop) {
          return _Sections(
            children: [
              image, heading, facts, if (about != null) about, if (boat != null) boat, weather, location, booking,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: _Sections(
                children: [image, heading, if (about != null) about, if (boat != null) boat, weather],
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(flex: 2, child: _Sections(children: [facts, location, booking])),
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
  const _SectionCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
                if (trailing != null) trailing!,
              ],
            ),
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
              l10n.scheduleNote,
              style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeatherPlaceholderCard extends StatelessWidget {
  const _WeatherPlaceholderCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SectionCard(
      title: l10n.weatherTitle,
      trailing: Chip(
        avatar: const Icon(Icons.wb_cloudy_outlined, size: 18),
        label: Text(l10n.comingSoon),
      ),
      child: Text(
        l10n.weatherPlaceholder,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
      ),
    );
  }
}
