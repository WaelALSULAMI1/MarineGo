import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/owner_listing.dart';
import '../theme/app_theme.dart';

/// Status chip with an icon as well as a colour, so the status does not depend on colour alone.
class ListingStatusBadge extends StatelessWidget {
  const ListingStatusBadge({super.key, required this.status});

  final ListingStatus status;

  static (IconData, Color) styleOf(ListingStatus status) => switch (status) {
        ListingStatus.draft => (Icons.edit_note, AppColors.muted),
        ListingStatus.pendingReview => (Icons.hourglass_top, AppColors.gold),
        ListingStatus.approved => (Icons.verified_outlined, const Color(0xFF0B7A5B)),
        ListingStatus.rejected => (Icons.block, AppColors.error),
        ListingStatus.archived => (Icons.inventory_2_outlined, AppColors.navyLight),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, color) = styleOf(status);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                status.label(AppLocalizations.of(context)),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
