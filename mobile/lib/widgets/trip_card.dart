import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/formatters.dart';
import '../models/trip.dart';
import '../theme/app_theme.dart';
import 'icon_label.dart';
import 'trip_image.dart';

class TripCard extends StatelessWidget {
  const TripCard({super.key, required this.trip, required this.onTap});

  final Trip trip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final schedule = l10n.timeRange(formatTime(trip.startTime, l10n), formatTime(trip.endTime, l10n));

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 3 / 2,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TripImage(assetPath: trip.imageAsset),
                  PositionedDirectional(
                    top: AppSpacing.sm,
                    start: AppSpacing.sm,
                    end: AppSpacing.sm,
                    child: Row(
                      children: [
                        TripBadge(label: trip.category.label(l10n)),
                        const Spacer(),
                        if (trip.isShowcase)
                          TripBadge(label: l10n.showcaseBadge, color: AppColors.gold),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.localizedTitle(locale),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  IconLabel(icon: Icons.place_outlined, text: trip.localizedMarina(locale)),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.xs,
                    children: [
                      IconLabel(icon: Icons.schedule, text: schedule),
                      IconLabel(icon: Icons.timelapse, text: formatDuration(l10n, trip.durationMinutes)),
                      IconLabel(icon: Icons.people_outline, text: l10n.passengers(trip.capacity)),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.priceSar(formatPrice(trip.priceSar, locale)),
                    style: textTheme.titleLarge?.copyWith(
                      color: AppColors.ocean,
                      fontWeight: FontWeight.bold,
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

class TripBadge extends StatelessWidget {
  const TripBadge({super.key, required this.label, this.color = AppColors.navy});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
