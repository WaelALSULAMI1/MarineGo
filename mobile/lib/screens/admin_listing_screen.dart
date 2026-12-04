import 'dart:typed_data';

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/admin_review.dart';
import '../models/owner_listing.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../models/verification.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/auth_fields.dart';
import '../widgets/icon_label.dart';
import '../widgets/language_button.dart';
import '../widgets/listing_status_badge.dart';
import '../widgets/review_widgets.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';
import 'admin_owner_screen.dart';

const _moderationAction = 'listing';

/// From this content width the moderation panel sits beside the trip details.
const _twoColumnWidth = 960.0;

/// One owner listing for moderation: what customers see, whether its owner, boat and captain are verified,
/// and suspend or restore. Owners publish directly; administrators step in afterwards.
class AdminListingScreen extends StatefulWidget {
  const AdminListingScreen({
    super.key,
    required this.auth,
    required this.listingId,
    required this.onToggleLanguage,
  });

  final AuthController auth;
  final int listingId;
  final VoidCallback onToggleLanguage;

  @override
  State<AdminListingScreen> createState() => _AdminListingScreenState();
}

class _AdminListingScreenState extends State<AdminListingScreen> with ActionRunner {
  AdminListing? _listing;
  Object? _loadError;

  int get _id => widget.listingId;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<void> reload() async {
    try {
      final listing = await widget.auth.authorized((api, idToken) => api.fetchModerationListing(idToken, _id));
      if (mounted) {
        setState(() {
          _listing = listing;
          _loadError = null;
        });
      }
    } on Exception catch (error) {
      if (mounted && (_listing == null || (error is ApiException && error.statusCode == 404))) {
        setState(() {
          _listing = null;
          _loadError = error;
        });
      }
    }
  }

  Future<void> _setSuspension({required bool suspend}) async {
    final l10n = AppLocalizations.of(context);
    String? reason;
    if (suspend) {
      reason = await askReason(
        l10n.suspendListingTitle,
        label: l10n.suspensionReasonLabel,
        confirmLabel: l10n.actionSuspend,
        hint: l10n.suspendListingHint,
      );
      if (reason == null) {
        return;
      }
    } else if (!await confirmAction(l10n.restoreListingTitle, l10n.restoreListingBody, l10n.actionRestore)) {
      return;
    }
    if (!mounted) {
      return;
    }
    await runAction(_moderationAction, () async {
      final updated = await widget.auth.authorized((api, idToken) => api.setListingSuspension(idToken, _id, reason));
      if (mounted) {
        setState(() => _listing = updated);
      }
      return suspend ? l10n.listingSuspendedMessage : l10n.listingRestoredMessage;
    });
  }

  void _openOwner(AdminListing listing) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => AdminOwnerScreen(
          auth: widget.auth,
          ownerId: listing.ownerId,
          onToggleLanguage: widget.onToggleLanguage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final listing = _listing;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.moderationTitle, overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.administrator,
        builder: (context) => ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          children: [
            AdminContent(
              child: listing != null
                  ? _content(listing, l10n)
                  : _loadError == null
                      ? StatusMessage.loading(message: l10n.loadingReview)
                      : StatusMessage(
                          icon: Icons.cloud_off_outlined,
                          title: l10n.reviewLoadFailed,
                          message: reviewFailureText(_loadError!, l10n),
                          actionLabel: l10n.retry,
                          onAction: () {
                            setState(() => _loadError = null);
                            reload();
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(AdminListing listing, AppLocalizations l10n) {
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final header = _ListingHeader(listing: listing);
    final moderation = _Moderation(
      listing: listing,
      busy: busy == _moderationAction,
      enabled: busy == null,
      failure: failureOf(_moderationAction),
      onSuspend: () => _setSuspension(suspend: true),
      onRestore: () => _setSuspension(suspend: false),
      onOpenOwner: () => _openOwner(listing),
    );
    final facts = ReviewSection(
      icon: Icons.sailing_outlined,
      title: l10n.tripDetailsTitle,
      child: Column(
        children: [
          for (final (icon, label, value) in [
            (Icons.category_outlined, l10n.tripTypeLabel, listing.category.label(l10n)),
            (Icons.anchor, l10n.marinaLabel, localized(listing.marinaName, listing.marinaNameEn, locale)),
            ...tripFacts(
              l10n,
              price: listing.priceSar,
              bookingType: listing.bookingType,
              capacity: listing.capacity,
              startTime: listing.startTime,
              endTime: listing.endTime,
              durationMinutes: listing.durationMinutes,
              mapsUrl: null,
            ),
          ])
            FactRow(icon: icon, label: label, value: value),
        ],
      ),
    );
    final description = listing.description;
    final about = ReviewSection(
      icon: Icons.notes_outlined,
      title: l10n.aboutTrip,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (description != null) Text(description, style: textTheme.bodyLarge?.copyWith(height: 1.6)),
          if (listing.amenities.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final amenity in listing.amenities)
                  StatusPill(label: amenity.label(l10n), icon: amenity.icon, color: AppColors.navyLight),
              ],
            ),
          ],
        ],
      ),
    );
    final legacy = listing.legacyDocuments.isEmpty
        ? null
        : ReviewSection(
            icon: Icons.folder_copy_outlined,
            title: l10n.legacyDocumentsTitle,
            child: Spaced(
              gap: AppSpacing.md - 4,
              children: [
                InfoNote(message: l10n.legacyDocumentsHint, icon: Icons.history),
                for (final document in listing.legacyDocuments)
                  DocumentReviewCard(
                    document: document,
                    title: document.type.label(l10n),
                    busy: busy == document.id,
                    enabled: busy == null,
                    failure: failureOf(document.id),
                    onView: () => viewDocument(document.id, document.fileName!, () => _file(document)),
                    onDownload: () =>
                        downloadDocument(document.id, document.fileName!, document.contentType!, () => _file(document)),
                  ),
              ],
            ),
          );
    final history = ReviewSection(
      icon: Icons.history,
      title: l10n.historyTitle,
      child: ReviewHistory(
        events: listing.history,
        describe: (event) => event.documentType?.label(l10n) ?? l10n.historyListing(listing.id),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _twoColumnWidth) {
          return Spaced(children: [header, moderation, facts, about, if (legacy != null) legacy, history]);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: Spaced(children: [facts, about, if (legacy != null) legacy])),
                const SizedBox(width: AppSpacing.lg),
                Expanded(flex: 5, child: Spaced(children: [moderation, history])),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<Uint8List> _file(AdminDocument document) =>
      widget.auth.authorized((api, idToken) => api.downloadAdminDocument(idToken, document.id));
}

class _ListingHeader extends StatelessWidget {
  const _ListingHeader({required this.listing});

  final AdminListing listing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final metaStyle = textTheme.bodyLarge?.copyWith(color: AppColors.muted);
    final published = listing.publishedAt;
    return AdminSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ListingStatusBadge(status: listing.status),
              StatusPill(label: listing.category.label(l10n), icon: Icons.sailing_outlined, color: AppColors.navyLight),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            listing.title,
            style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              IconLabel(icon: Icons.storefront_outlined, text: listing.businessName, style: metaStyle),
              if (published != null)
                IconLabel(
                  icon: Icons.public,
                  text: l10n.publishedOn(DateFormat.yMMMd(l10n.localeName).format(published.toLocal())),
                  style: metaStyle,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Who stands behind the trip and whether they are verified, why it could not be published or booked, and
/// the suspend or restore action.
class _Moderation extends StatelessWidget {
  const _Moderation({
    required this.listing,
    required this.busy,
    required this.enabled,
    required this.failure,
    required this.onSuspend,
    required this.onRestore,
    required this.onOpenOwner,
  });

  final AdminListing listing;
  final bool busy;
  final bool enabled;
  final String? failure;
  final VoidCallback onSuspend;
  final VoidCallback onRestore;
  final VoidCallback onOpenOwner;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final boatStatus = listing.boatStatus;
    final captainStatus = listing.captainStatus;
    Widget state(IconData icon, String label, String? value, (IconData, Color)? style) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
        child: Row(
          children: [
            Icon(icon, color: AppColors.teal, size: 22),
            const SizedBox(width: AppSpacing.md - 4),
            Expanded(child: Text(label, style: textTheme.bodyLarge?.copyWith(color: AppColors.ink))),
            if (value != null && style != null)
              StatusPill(label: value, icon: style.$1, color: style.$2)
            else
              Text(l10n.notChosen, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
          ],
        ),
      );
    }

    return AdminSurface(
      accent: listing.status == ListingStatus.suspended ? AppColors.error : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(icon: Icons.shield_outlined, title: l10n.moderationPanelTitle),
          const SizedBox(height: AppSpacing.md - 4),
          state(Icons.storefront_outlined, listing.businessName, listing.ownerStatus.label(l10n), listing.ownerStatus.style),
          state(Icons.directions_boat_outlined, listing.boatName ?? l10n.boatLabel, boatStatus?.label(l10n), boatStatus?.style),
          state(
            Icons.person_pin_outlined,
            listing.captainName ?? l10n.captainLabel,
            captainStatus?.label(l10n),
            captainStatus?.style,
          ),
          if (listing.blockers.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            _BlockerList(blockers: listing.blockers),
          ],
          if (listing.moderationNote != null) ...[
            const SizedBox(height: AppSpacing.md - 4),
            NoteBox(text: l10n.suspensionNote(listing.moderationNote!), color: AppColors.error),
          ],
          const SizedBox(height: AppSpacing.md),
          if (listing.status == ListingStatus.published)
            OutlinedButton.icon(
              onPressed: enabled ? onSuspend : null,
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.pause_circle_outline),
              label: Text(l10n.suspendListing),
            )
          else if (listing.status == ListingStatus.suspended)
            FilledButton.icon(
              onPressed: enabled && listing.blockers.isEmpty ? onRestore : null,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.restore),
              label: Text(l10n.restoreListing),
            )
          else
            InfoNote(message: l10n.moderationNotPublished, color: AppColors.gold, background: AppColors.goldSoft),
          const SizedBox(height: AppSpacing.sm),
          TextButton.icon(
            onPressed: onOpenOwner,
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.manage_accounts_outlined),
            label: Text(l10n.openOwner),
          ),
          if (busy) ...[const SizedBox(height: AppSpacing.sm), const LinearProgressIndicator(minHeight: 3)],
          if (failure != null) ...[const SizedBox(height: AppSpacing.sm), FormErrorText(message: failure!)],
        ],
      ),
    );
  }
}

/// What keeps a listing from being published or booked, one line per reason.
class _BlockerList extends StatelessWidget {
  const _BlockerList({required this.blockers});

  final List<PublishBlocker> blockers;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md - 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.blockersTitle, style: textTheme.titleSmall?.copyWith(color: AppColors.ink)),
            for (final blocker in blockers)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.radio_button_unchecked, size: 18, color: AppColors.gold),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text(blocker.label(l10n), style: textTheme.bodyMedium)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
