import 'dart:typed_data';

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/admin_review.dart';
import '../models/listing_document.dart';
import '../models/owner_listing.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../services/document_files.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/auth_fields.dart';
import '../widgets/icon_label.dart';
import '../widgets/language_button.dart';
import '../widgets/listing_documents_section.dart';
import '../widgets/listing_status_badge.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';

/// Marks the listing decision as the running action; document actions use their [DocumentType].
const _listingAction = 'listing';

/// From this content width the review shows the documents beside the decision panel.
const _twoColumnWidth = 960.0;

/// One submitted listing with its documents, checks and review history, and the review decisions.
/// The server checks every rule again; the buttons here only avoid requests that would be refused.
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

class _AdminListingScreenState extends State<AdminListingScreen> {
  AdminListing? _listing;
  Object? _loadError;

  /// The running action, [_listingAction] or a document type. Only one runs at a time, so nothing is sent twice.
  Object? _busy;

  /// The action whose failure is shown, next to its buttons.
  Object? _failedAction;
  String? _failure;

  int get _id => widget.listingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final listing = await widget.auth.authorized((api, idToken) => api.fetchReviewListing(idToken, _id));
      if (mounted) {
        setState(() {
          _listing = listing;
          _loadError = null;
        });
      }
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        // A listing the owner took back is no longer shown; other errors keep the last loaded state on screen.
        if (_listing == null || (error is ApiException && error.statusCode == 404)) {
          _listing = null;
          _loadError = error;
        }
      });
    }
  }

  void _retry() {
    setState(() => _loadError = null);
    _load();
  }

  Future<bool> _confirm(String title, String message, String confirmLabel) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.verified_outlined, color: AppColors.success, size: 32),
        title: Text(title, textAlign: TextAlign.center),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Text(message, textAlign: TextAlign.center),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.success, minimumSize: const Size(120, 48)),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<String?> _askReason(String title, String label) {
    return showDialog<String>(context: context, builder: (context) => ReasonDialog(title: title, label: label));
  }

  /// Runs [action] for [key] with a busy state. A refused decision reloads the listing, because it changed.
  Future<void> _run(Object key, Future<String?> Function() action) async {
    if (_busy != null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = key;
      _failure = null;
      _failedAction = null;
    });
    try {
      final message = await action();
      if (message != null) {
        messenger.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: AppColors.mint),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(message)),
              ],
            ),
          ),
        );
      }
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _failure = reviewFailureText(error, l10n);
        _failedAction = key;
      });
      if (error is ApiException && (error.statusCode == 404 || error.statusCode == 409)) {
        await _load();
      }
    } finally {
      if (mounted) {
        setState(() => _busy = null);
      }
    }
  }

  Future<void> _reviewDocument(AdminDocument document, ReviewDecision decision) async {
    final l10n = AppLocalizations.of(context);
    final label = document.type.label(l10n);
    String? note;
    if (decision == ReviewDecision.approved) {
      if (!await _confirm(l10n.confirmDocumentApproveTitle, l10n.confirmDocumentApproveBody(label), l10n.actionApprove)) {
        return;
      }
    } else {
      note = await _askReason(l10n.rejectDocumentTitle(label), l10n.rejectionNoteLabel);
      if (note == null) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    await _run(document.type, () async {
      await widget.auth.authorized(
        (api, idToken) => api.reviewDocument(
          idToken,
          _id,
          document.type,
          decision: decision,
          note: note,
          expectedVersion: document.version!,
        ),
      );
      await _load();
      return decision == ReviewDecision.approved ? l10n.documentApprovedMessage : l10n.documentRejectedMessage;
    });
  }

  Future<void> _approveListing(AdminListing listing) async {
    final l10n = AppLocalizations.of(context);
    if (!await _confirm(l10n.confirmApproveListingTitle, l10n.confirmApproveListingBody, l10n.approveListing) ||
        !mounted) {
      return;
    }
    await _run(_listingAction, () async {
      final updated = await widget.auth.authorized(
        (api, idToken) => api.approveListing(idToken, _id, expectedVersion: listing.version),
      );
      if (mounted) {
        setState(() => _listing = updated);
      }
      return l10n.listingApprovedMessage;
    });
  }

  Future<void> _rejectListing(AdminListing listing) async {
    final l10n = AppLocalizations.of(context);
    final reason = await _askReason(l10n.rejectListingTitle, l10n.rejectionReasonLabel);
    if (reason == null || !mounted) {
      return;
    }
    await _run(_listingAction, () async {
      final updated = await widget.auth.authorized(
        (api, idToken) => api.rejectListing(idToken, _id, reason: reason, expectedVersion: listing.version),
      );
      if (mounted) {
        setState(() => _listing = updated);
      }
      return l10n.listingRejectedMessage;
    });
  }

  Future<Uint8List> _fetchFile(DocumentType type) =>
      widget.auth.authorized((api, idToken) => api.downloadReviewDocument(idToken, _id, type));

  Future<void> _view(AdminDocument document) async {
    Uint8List? bytes;
    await _run(document.type, () async {
      bytes = await _fetchFile(document.type);
      return null;
    });
    final image = bytes;
    if (image != null && mounted) {
      await showDocumentPreview(context, document.fileName!, image);
    }
  }

  Future<void> _download(AdminDocument document) async {
    final l10n = AppLocalizations.of(context);
    await _run(document.type, () async {
      final bytes = await _fetchFile(document.type);
      final saved = await DocumentFiles.save(document.fileName!, bytes, document.contentType!);
      return saved ? l10n.documentSaved : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final listing = _listing;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reviewRequest, overflow: TextOverflow.ellipsis),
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
                          onAction: _retry,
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
    final header = _ReviewHeader(listing: listing);
    final decision = _Decision(
      listing: listing,
      busy: _busy,
      failure: _failedAction == _listingAction ? _failure : null,
      onApprove: () => _approveListing(listing),
      onReject: () => _rejectListing(listing),
    );
    final documents = AdminSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            icon: Icons.folder_copy_outlined,
            title: l10n.requiredDocumentsTitle,
            subtitle: listing.isPending ? l10n.requiredDocumentsHint : null,
          ),
          const SizedBox(height: AppSpacing.md),
          InfoNote(message: l10n.reviewDisclaimer, icon: Icons.policy_outlined),
          for (final document in listing.documents) ...[
            const SizedBox(height: AppSpacing.md - 4),
            _DocumentReview(
              document: document,
              canDecide: listing.isPending,
              busy: _busy == document.type,
              enabled: _busy == null,
              failure: _failedAction == document.type ? _failure : null,
              onView: () => _view(document),
              onDownload: () => _download(document),
              onApprove: () => _reviewDocument(document, ReviewDecision.approved),
              onReject: () => _reviewDocument(document, ReviewDecision.rejected),
            ),
          ],
        ],
      ),
    );
    final operator = _Section(
      icon: Icons.storefront_outlined,
      title: l10n.operatorTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Line(label: l10n.businessNameLabel, value: localized(listing.businessName, listing.businessNameEn, locale)),
          _Line(label: l10n.ownerNameLabel, value: listing.ownerName),
          if (listing.contactNumber != null)
            _Line(label: l10n.contactNumberLabel, value: listing.contactNumber!, ltr: true),
        ],
      ),
    );
    final facts = _Section(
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
              mapsUrl: listing.marinaMapsUrl,
            ),
          ])
            _Fact(icon: icon, label: label, value: value),
        ],
      ),
    );
    final description = listing.description;
    final about = description == null
        ? null
        : _Section(
            icon: Icons.notes_outlined,
            title: l10n.aboutTrip,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description, style: textTheme.bodyLarge?.copyWith(height: 1.6)),
                if (listing.descriptionEn != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(l10n.englishVersion, style: textTheme.titleSmall?.copyWith(color: AppColors.muted)),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    listing.descriptionEn!,
                    textDirection: TextDirection.ltr,
                    style: textTheme.bodyLarge?.copyWith(height: 1.6),
                  ),
                ],
              ],
            ),
          );
    final boat = listing.boatDetails == null
        ? null
        : _Section(
            icon: Icons.directions_boat_outlined,
            title: l10n.boatDetailsTitle,
            child: Text(listing.boatDetails!, style: textTheme.bodyLarge?.copyWith(height: 1.6)),
          );
    final history = _Section(icon: Icons.history, title: l10n.historyTitle, child: _History(events: listing.history));

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _twoColumnWidth) {
          // Phones and tablets follow the reviewer's order: what it is, the documents, then the decision.
          return _Spaced(
            children: [
              header,
              documents,
              decision,
              operator,
              facts,
              if (about != null) about,
              if (boat != null) boat,
              history,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 7,
                  child: _Spaced(children: [documents, facts, if (about != null) about, if (boat != null) boat]),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(flex: 5, child: _Spaced(children: [decision, operator, history])),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Spaced extends StatelessWidget {
  const _Spaced({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.lg),
          child,
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.child});

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AdminSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [SectionHeader(icon: icon, title: title), const SizedBox(height: AppSpacing.md - 4), child],
      ),
    );
  }
}

/// What is being reviewed: status, title, operator, marina, submission date and document progress.
class _ReviewHeader extends StatelessWidget {
  const _ReviewHeader({required this.listing});

  final AdminListing listing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final submitted = listing.submittedAt;
    final approved = listing.documents.where((document) => document.status == DocumentReviewStatus.approved).length;
    final total = listing.documents.length;
    final metaStyle = textTheme.bodyLarge?.copyWith(color: AppColors.muted);
    return AdminSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ListingStatusBadge(status: listing.status),
              StatusPill(label: listing.category.label(l10n), icon: Icons.sailing_outlined, color: AppColors.navyLight),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            localized(listing.title, listing.titleEn, locale),
            style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          if (listing.titleEn != null && locale != 'en') ...[
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(listing.titleEn!, textDirection: TextDirection.ltr, style: metaStyle),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              IconLabel(
                icon: Icons.storefront_outlined,
                text: localized(listing.businessName, listing.businessNameEn, locale),
                style: metaStyle,
              ),
              IconLabel(
                icon: Icons.place_outlined,
                text: localized(listing.marinaName, listing.marinaNameEn, locale),
                style: metaStyle,
              ),
              if (submitted != null)
                IconLabel(
                  icon: Icons.event_outlined,
                  text: l10n.submittedOn(DateFormat.yMMMd(locale).format(submitted.toLocal())),
                  style: metaStyle,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          Row(
            children: [
              Icon(
                approved == total ? Icons.task_alt : Icons.description_outlined,
                size: 20,
                color: approved == total ? AppColors.success : AppColors.navyLight,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.queueDocsApproved(approved, total),
                  style: textTheme.titleSmall?.copyWith(color: AppColors.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ProgressTrack(value: total == 0 ? 0 : approved / total, height: 8),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.ltr = false});

  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm - 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
          const SizedBox(height: 2),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              textDirection: ltr ? TextDirection.ltr : null,
              style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Icon(icon, color: AppColors.teal, size: 22),
          const SizedBox(width: AppSpacing.md - 4),
          Expanded(child: Text(label, style: textTheme.bodyLarge?.copyWith(color: AppColors.muted))),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

Color _decisionColor(ReviewDecision decision) =>
    decision == ReviewDecision.approved ? AppColors.success : AppColors.error;

class _Decision extends StatelessWidget {
  const _Decision({
    required this.listing,
    required this.busy,
    required this.failure,
    required this.onApprove,
    required this.onReject,
  });

  final AdminListing listing;
  final Object? busy;
  final String? failure;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final last = listing.lastReview;
    final idle = busy == null;
    return AdminSurface(
      accent: listing.isPending ? AppColors.teal : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(icon: Icons.gavel_outlined, title: l10n.decisionTitle),
          const SizedBox(height: AppSpacing.md),
          if (last != null) ...[
            DecoratedBox(
              decoration: BoxDecoration(
                color: last.decision == ReviewDecision.approved ? AppColors.successSoft : AppColors.errorSoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md - 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.lastReviewTitle, style: textTheme.labelLarge?.copyWith(color: AppColors.muted)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${last.decision.label(l10n)} · '
                      '${l10n.reviewedByOn(last.reviewerName, DateFormat.yMMMd(l10n.localeName).format(last.reviewedAt.toLocal()))}',
                      style: textTheme.titleSmall?.copyWith(color: _decisionColor(last.decision)),
                    ),
                    if (last.note != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(last.note!, style: textTheme.bodyLarge?.copyWith(color: AppColors.ink)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (!listing.isPending)
            InfoNote(
              message: l10n.reviewNotAvailable,
              color: AppColors.gold,
              background: AppColors.goldSoft,
            )
          else ...[
            if (listing.canApprove)
              InfoNote(
                message: l10n.decisionReady,
                icon: Icons.task_alt,
                color: AppColors.success,
                background: AppColors.successSoft,
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md - 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.decisionBlockedTitle, style: textTheme.titleSmall?.copyWith(color: AppColors.ink)),
                      for (final blocker in listing.approvalBlockers)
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
              ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: idle && listing.canApprove ? onApprove : null,
              style: FilledButton.styleFrom(backgroundColor: AppColors.success),
              icon: const Icon(Icons.verified_outlined),
              label: Text(l10n.approveListing),
            ),
            const SizedBox(height: AppSpacing.sm + 2),
            OutlinedButton.icon(
              onPressed: idle ? onReject : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(color: idle ? AppColors.error : AppColors.outline),
              ),
              icon: const Icon(Icons.block),
              label: Text(l10n.rejectListing),
            ),
          ],
          if (busy == _listingAction) ...[
            const SizedBox(height: AppSpacing.md - 4),
            const LinearProgressIndicator(minHeight: 3),
          ],
          if (failure != null) ...[
            const SizedBox(height: AppSpacing.md - 4),
            FormErrorText(message: failure!),
          ],
        ],
      ),
    );
  }
}

(IconData, Color) _resultStyle(CheckResult result) => switch (result) {
      CheckResult.passed => (Icons.check_circle_outline, AppColors.success),
      CheckResult.warning => (Icons.info_outline, AppColors.gold),
      CheckResult.failed => (Icons.cancel_outlined, AppColors.error),
    };

String _checkText(DocumentCheck check, AdminDocument document, AppLocalizations l10n) {
  final passed = check.result == CheckResult.passed;
  final expiry = document.expiryDate;
  final date = expiry == null ? '' : DateFormat.yMMMd(l10n.localeName).format(expiry);
  return switch (check.code) {
    CheckCode.filePresent => passed ? l10n.checkFileStored : l10n.checkFileMissing,
    CheckCode.fileType => passed ? l10n.checkTypeMatches : l10n.checkTypeMismatch,
    CheckCode.fileSize => passed ? l10n.checkSizeOk : l10n.checkSizeMismatch,
    CheckCode.expiryDate => switch (document.expiryState) {
        ExpiryState.notProvided =>
          check.result == CheckResult.failed ? l10n.expiryRequired : l10n.expiryNotProvided,
        ExpiryState.valid => l10n.expiryValid(date),
        ExpiryState.expiringSoon => l10n.expiryExpiringSoon(date),
        ExpiryState.expired => l10n.expiryExpired(date),
      },
  };
}

/// One required document: its status, file, automatic check results, and the view, download and decision actions.
class _DocumentReview extends StatelessWidget {
  const _DocumentReview({
    required this.document,
    required this.canDecide,
    required this.busy,
    required this.enabled,
    required this.failure,
    required this.onView,
    required this.onDownload,
    required this.onApprove,
    required this.onReject,
  });

  final AdminDocument document;
  final bool canDecide;
  final bool busy;
  final bool enabled;
  final String? failure;
  final VoidCallback onView;
  final VoidCallback onDownload;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd(l10n.localeName);
    final (icon, color) = documentStatusStyle(document.status, hasFile: document.hasFile);
    final (summaryIcon, summaryColor) = _resultStyle(document.formatChecks);
    final uploadedAt = document.uploadedAt;
    final reviewedAt = document.reviewedAt;
    final details = [
      if (document.hasFile && document.sizeBytes != null) formatFileSize(document.sizeBytes!, l10n),
      if (document.hasFile && uploadedAt != null) l10n.documentUploadedOn(dateFormat.format(uploadedAt.toLocal())),
    ];
    final canApprove = canDecide &&
        document.hasFile &&
        document.status != DocumentReviewStatus.approved &&
        document.formatChecks != CheckResult.failed;
    final canReject = canDecide && document.hasFile && document.status != DocumentReviewStatus.rejected;
    final metaStyle = textTheme.bodyMedium?.copyWith(color: AppColors.muted);
    const decisionSize = Size(0, 48);
    final approveButton = FilledButton.icon(
      onPressed: enabled ? onApprove : null,
      style: FilledButton.styleFrom(backgroundColor: AppColors.success, minimumSize: decisionSize),
      icon: const Icon(Icons.task_alt),
      label: Text(l10n.actionApprove),
    );
    final rejectButton = OutlinedButton.icon(
      onPressed: enabled ? onReject : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.error,
        minimumSize: decisionSize,
        side: BorderSide(color: enabled ? AppColors.error : AppColors.outline),
      ),
      icon: const Icon(Icons.block),
      label: Text(l10n.actionReject),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md + 2),
        border: Border.all(color: AppColors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm + 2),
                  ),
                  child: SizedBox.square(dimension: 44, child: Icon(icon, color: color)),
                ),
                const SizedBox(width: AppSpacing.md - 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        document.type.label(l10n),
                        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                      ),
                      const SizedBox(height: 6),
                      StatusPill(
                        label: document.hasFile ? adminDocumentStatus(document.status, l10n) : l10n.documentNotUploaded,
                        icon: icon,
                        color: color,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (document.hasFile) ...[
              const SizedBox(height: AppSpacing.md - 4),
              IconLabel(
                icon: document.isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined,
                text: document.fileName!,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 22),
                  child: Text(details.join(' · '), style: metaStyle),
                ),
              ],
            ],
            if (reviewedAt != null && document.reviewerName != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.reviewedByOn(document.reviewerName!, dateFormat.format(reviewedAt.toLocal())), style: metaStyle),
            ],
            if (document.reviewNote != null) ...[
              const SizedBox(height: AppSpacing.sm),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: const BorderDirectional(start: BorderSide(color: AppColors.navyLight, width: 3)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  child: Text(l10n.documentReviewNote(document.reviewNote!), style: textTheme.bodyMedium),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md - 4),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadius.sm + 2),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md - 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(summaryIcon, size: 20, color: summaryColor),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            document.formatChecks.summary(l10n),
                            style: textTheme.titleSmall?.copyWith(color: summaryColor),
                          ),
                        ),
                      ],
                    ),
                    for (final check in document.checks)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs, top: AppSpacing.sm - 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(_resultStyle(check.result).$1, size: 16, color: _resultStyle(check.result).$2),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: Text(_checkText(check, document, l10n), style: textTheme.bodyMedium)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (document.hasFile) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  if (document.isImage)
                    TextButton.icon(
                      onPressed: enabled ? onView : null,
                      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                      icon: const Icon(Icons.visibility_outlined),
                      label: Text(l10n.documentView),
                    ),
                  TextButton.icon(
                    onPressed: enabled ? onDownload : null,
                    style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                    icon: const Icon(Icons.download),
                    label: Text(l10n.documentDownload),
                  ),
                ],
              ),
            ],
            if (canApprove || canReject) ...[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  if (canReject) Expanded(child: rejectButton),
                  if (canReject && canApprove) const SizedBox(width: AppSpacing.sm + 4),
                  if (canApprove) Expanded(child: approveButton),
                ],
              ),
            ],
            if (busy) ...[
              const SizedBox(height: AppSpacing.md - 4),
              const LinearProgressIndicator(minHeight: 3),
            ],
            if (failure != null) ...[
              const SizedBox(height: AppSpacing.sm),
              FormErrorText(message: failure!),
            ],
          ],
        ),
      ),
    );
  }
}

/// Past decisions as a timeline, newest first as the server sends them.
class _History extends StatelessWidget {
  const _History({required this.events});

  final List<ReviewEvent> events;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd(l10n.localeName);
    if (events.isEmpty) {
      return Text(l10n.historyEmpty, style: textTheme.bodyLarge?.copyWith(color: AppColors.muted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, event) in events.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      const SizedBox(height: 2),
                      Icon(
                        event.decision == ReviewDecision.approved ? Icons.task_alt : Icons.block,
                        size: 20,
                        color: _decisionColor(event.decision),
                      ),
                      if (index < events.length - 1)
                        const Expanded(child: VerticalDivider(width: 2, thickness: 2, color: AppColors.outline)),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: index < events.length - 1 ? AppSpacing.md : 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.documentType == null
                              ? l10n.historyWholeListing
                              : l10n.historyUpload(
                                  event.documentType!.label(l10n),
                                  dateFormat.format(event.documentUploadedAt!.toLocal()),
                                ),
                          style: textTheme.titleSmall?.copyWith(color: AppColors.ink),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${event.decision.label(l10n)} · '
                          '${l10n.reviewedByOn(event.reviewerName, dateFormat.format(event.createdAt.toLocal()))}',
                          style: textTheme.bodyMedium?.copyWith(color: _decisionColor(event.decision)),
                        ),
                        if (event.note != null) ...[
                          const SizedBox(height: 2),
                          Text(event.note!, style: textTheme.bodyMedium?.copyWith(color: AppColors.ink)),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Asks for the reason of a rejection. Mirrors the server rule: at least 5 characters, including letters.
class ReasonDialog extends StatefulWidget {
  const ReasonDialog({super.key, required this.title, required this.label});

  final String title;
  final String label;

  static String? validate(String? value, AppLocalizations l10n) {
    final text = (value ?? '').trim().replaceAll(RegExp(r'[ \t]+'), ' ');
    final hasLetter = RegExp(r'\p{L}', unicode: true).hasMatch(text);
    return text.length >= 5 && hasLetter ? null : l10n.rejectionNoteRequired;
  }

  @override
  State<ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<ReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: const BorderSide(color: AppColors.outline),
    );
    return AlertDialog(
      icon: const Icon(Icons.report_outlined, color: AppColors.error, size: 32),
      title: Text(widget.title, textAlign: TextAlign.center),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, minWidth: 280),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.rejectionDialogHint, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _controller,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: 1000,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  labelText: widget.label,
                  alignLabelWithHint: true,
                  filled: true,
                  fillColor: AppColors.surfaceMuted,
                  border: border,
                  enabledBorder: border,
                  focusedBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.teal, width: 2)),
                  errorBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.error)),
                  focusedErrorBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.error, width: 2)),
                ),
                validator: (value) => ReasonDialog.validate(value, l10n),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: const Size(120, 48)),
          child: Text(l10n.actionReject),
        ),
      ],
    );
  }
}
