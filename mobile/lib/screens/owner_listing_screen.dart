import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/owner_listing.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_fields.dart';
import '../widgets/centered_content.dart';
import '../widgets/icon_label.dart';
import '../widgets/language_button.dart';
import '../widgets/listing_documents_section.dart';
import 'owner_manifest_screen.dart';
import '../widgets/listing_status_badge.dart';
import '../widgets/notice_banner.dart';
import '../widgets/section_card.dart';
import '../widgets/role_gate.dart';
import '../widgets/trip_card.dart';
import '../widgets/trip_image.dart';
import 'listing_form_screen.dart';

/// One of the owner's listings, with its status and the actions the server allows for it.
class OwnerListingScreen extends StatefulWidget {
  const OwnerListingScreen({
    super.key,
    required this.auth,
    required this.listing,
    required this.onToggleLanguage,
  });

  final AuthController auth;
  final OwnerListing listing;
  final VoidCallback onToggleLanguage;

  @override
  State<OwnerListingScreen> createState() => _OwnerListingScreenState();
}

class _OwnerListingScreenState extends State<OwnerListingScreen> {
  late OwnerListing _listing = widget.listing;

  /// Keeps the documents section's state when the layout switches between phone and desktop.
  final _documentsKey = GlobalKey();
  bool _busy = false;
  String? _failure;

  Future<bool> _confirm(String title, String message, String confirmLabel, {bool destructive = false}) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.cancel)),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: destructive ? TextButton.styleFrom(foregroundColor: AppColors.error) : null,
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _edit() async {
    final updated = await Navigator.of(context).push<OwnerListing>(
      MaterialPageRoute(
        builder: (context) => ListingFormScreen(
          auth: widget.auth,
          onToggleLanguage: widget.onToggleLanguage,
          existing: _listing,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _listing = updated);
    }
  }

  Future<void> _perform(ListingAction action) async {
    if (_busy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = switch (action) {
      ListingAction.submit =>
        await _confirm(l10n.confirmSubmitTitle, l10n.confirmSubmitBody, l10n.actionSubmit),
      ListingAction.archive =>
        await _confirm(l10n.confirmArchiveTitle, l10n.confirmArchiveBody, l10n.actionArchive, destructive: true),
      ListingAction.delete =>
        await _confirm(l10n.confirmDeleteTitle, l10n.confirmDeleteBody, l10n.actionDelete, destructive: true),
      _ => true,
    };
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final id = _listing.id;
    try {
      if (action == ListingAction.delete) {
        await widget.auth.authorized((api, idToken) => api.deleteListing(idToken, id));
        messenger.showSnackBar(SnackBar(content: Text(l10n.listingDeleted)));
        if (mounted) {
          Navigator.of(context).pop();
        }
        return;
      }
      final updated = await widget.auth.authorized((api, idToken) => api.changeListingStatus(idToken, id, action));
      if (!mounted) {
        return;
      }
      setState(() => _listing = updated);
      messenger.showSnackBar(SnackBar(content: Text(_successText(action, l10n))));
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _failure = listingFailureText(error, l10n));
      if (error is ApiException && error.statusCode == 409) {
        await _refresh();
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// Loads the current state after the server refused an action, for example in another tab.
  Future<void> _refresh() async {
    try {
      final current = await widget.auth.authorized((api, idToken) => api.fetchOwnerListing(idToken, _listing.id));
      if (mounted) {
        setState(() => _listing = current);
      }
    } on Exception {
      // The refusal message is already shown.
    }
  }

  static String _successText(ListingAction action, AppLocalizations l10n) => switch (action) {
        ListingAction.submit => l10n.listingSubmitted,
        ListingAction.withdraw => l10n.listingWithdrawn,
        ListingAction.archive => l10n.listingArchived,
        ListingAction.restore => l10n.listingRestored,
        ListingAction.edit || ListingAction.delete => '',
      };

  void _openManifest() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => OwnerManifestScreen(
          auth: widget.auth,
          onToggleLanguage: widget.onToggleLanguage,
          listingId: _listing.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_listing.localizedTitle(l10n.localeName), overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.boatOwner,
        builder: (context) => ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          children: [CenteredContent(child: _content(l10n))],
        ),
      ),
    );
  }

  Widget _content(AppLocalizations l10n) {
    final listing = _listing;
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(aspectRatio: 3 / 2, child: TripImage(assetPath: listing.imageAsset)),
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            ListingStatusBadge(status: listing.status),
            TripBadge(label: listing.category.label(l10n)),
            if (listing.isShowcase) TripBadge(label: l10n.showcaseBadge, color: AppColors.gold),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(listing.localizedTitle(locale), style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        if (listing.titleEn != null && locale != 'en') Text(listing.titleEn!, textDirection: TextDirection.ltr),
        const SizedBox(height: AppSpacing.xs),
        IconLabel(icon: Icons.place_outlined, text: listing.localizedMarina(locale)),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.lastUpdated(DateFormat.yMMMd(locale).add_jm().format(listing.updatedAt.toLocal())),
          style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
        ),
      ],
    );
    final status = SectionCard(
      title: l10n.listingStatusTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(listing.status.explanation(l10n)),
          if (listing.rejectionToAddress != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _ReviewFeedback(listing: listing),
          ],
          if (listing.isShowcase) ...[
            const SizedBox(height: AppSpacing.sm),
            NoticeBanner(message: l10n.showcaseReadOnly),
          ] else if (!listing.can(ListingAction.submit) && listing.can(ListingAction.edit)) ...[
            const SizedBox(height: AppSpacing.sm),
            NoticeBanner(
              message: listing.missingDocuments.isEmpty
                  ? l10n.listingIncompleteNotice
                  : l10n.missingDocumentsNotice(listing.missingDocuments.map((type) => type.label(l10n)).join(l10n.listSeparator)),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          _Actions(listing: listing, busy: _busy, onEdit: _edit, onAction: _perform),
          if (_busy) ...[
            const SizedBox(height: AppSpacing.sm),
            const LinearProgressIndicator(minHeight: 2),
          ],
          if (_failure != null) ...[
            const SizedBox(height: AppSpacing.sm),
            FormErrorText(message: _failure!),
          ],
        ],
      ),
    );
    final facts = FactList(
      facts: tripFacts(
        l10n,
        price: listing.priceSar,
        bookingType: listing.bookingType,
        capacity: listing.capacity,
        startTime: listing.startTime,
        endTime: listing.endTime,
        durationMinutes: listing.durationMinutes,
        mapsUrl: listing.marinaMapsUrl,
      ),
    );
    final description = listing.description;
    final about = description == null
        ? null
        : SectionCard(
            title: l10n.aboutTrip,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description),
                if (listing.descriptionEn != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(l10n.englishVersion, style: textTheme.titleSmall),
                  Text(listing.descriptionEn!, textDirection: TextDirection.ltr),
                ],
              ],
            ),
          );
    final boat = listing.boatDetails == null
        ? null
        : SectionCard(title: l10n.boatDetailsTitle, child: Text(listing.boatDetails!));
    // Showcase listings can never be booked, so they have no passengers.
    final passengers = listing.isShowcase
        ? null
        : SectionCard(
            title: l10n.passengerListTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.passengerListHint),
                const SizedBox(height: AppSpacing.md - 4),
                OutlinedButton.icon(
                  onPressed: _openManifest,
                  icon: const Icon(Icons.assignment_ind_outlined),
                  label: Text(l10n.viewPassengerList),
                ),
              ],
            ),
          );
    final documents = ListingDocumentsSection(
      key: _documentsKey,
      auth: widget.auth,
      listing: listing,
      onChanged: _refresh,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.desktop) {
          return SpacedColumn(
            children: [
              heading,
              status,
              if (passengers != null) passengers,
              documents,
              image,
              facts,
              if (about != null) about,
              if (boat != null) boat,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: SpacedColumn(children: [image, heading, if (about != null) about, if (boat != null) boat]),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              flex: 2,
              child: SpacedColumn(children: [status, if (passengers != null) passengers, documents, facts]),
            ),
          ],
        );
      },
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.listing, required this.busy, required this.onEdit, required this.onAction});

  final OwnerListing listing;
  final bool busy;
  final VoidCallback onEdit;
  final ValueChanged<ListingAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    VoidCallback? run(ListingAction action) => busy ? null : () => onAction(action);
    final buttons = <Widget>[
      if (listing.can(ListingAction.submit))
        FilledButton.icon(onPressed: run(ListingAction.submit), icon: const Icon(Icons.send), label: Text(l10n.actionSubmit)),
      if (listing.can(ListingAction.edit))
        OutlinedButton.icon(onPressed: busy ? null : onEdit, icon: const Icon(Icons.edit), label: Text(l10n.actionEdit)),
      if (listing.can(ListingAction.withdraw))
        OutlinedButton.icon(
          onPressed: run(ListingAction.withdraw),
          icon: const Icon(Icons.undo),
          label: Text(l10n.actionWithdraw),
        ),
      if (listing.can(ListingAction.restore))
        OutlinedButton.icon(
          onPressed: run(ListingAction.restore),
          icon: const Icon(Icons.unarchive_outlined),
          label: Text(l10n.actionRestore),
        ),
      if (listing.can(ListingAction.archive))
        OutlinedButton.icon(
          onPressed: run(ListingAction.archive),
          icon: const Icon(Icons.archive_outlined),
          label: Text(l10n.actionArchive),
        ),
      if (listing.can(ListingAction.delete))
        TextButton.icon(
          onPressed: run(ListingAction.delete),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          icon: const Icon(Icons.delete_outline),
          label: Text(l10n.actionDelete),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, button) in buttons.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.sm),
          button,
        ],
      ],
    );
  }
}

/// The administrator's reason for rejecting the listing, while the owner still has to act on it.
class _ReviewFeedback extends StatelessWidget {
  const _ReviewFeedback({required this.listing});

  final OwnerListing listing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final reviewedAt = listing.reviewedAt;
    final title = listing.status == ListingStatus.rejected || reviewedAt == null
        ? l10n.rejectionReasonTitle
        : l10n.previousReviewFeedback(DateFormat.yMMMd(l10n.localeName).format(reviewedAt.toLocal()));
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.06),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.feedback_outlined, color: AppColors.error),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text(listing.rejectionToAddress!),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
