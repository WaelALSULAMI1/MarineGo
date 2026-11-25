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
import '../widgets/auth_fields.dart';
import '../widgets/centered_content.dart';
import '../widgets/icon_label.dart';
import '../widgets/language_button.dart';
import '../widgets/listing_documents_section.dart';
import '../widgets/listing_status_badge.dart';
import '../widgets/notice_banner.dart';
import '../widgets/role_gate.dart';
import '../widgets/section_card.dart';
import '../widgets/status_message.dart';
import '../widgets/trip_card.dart';

const _approvedColor = Color(0xFF0B7A5B);

/// Marks the listing decision as the running action; document actions use their [DocumentType].
const _listingAction = 'listing';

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
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(confirmLabel)),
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
        messenger.showSnackBar(SnackBar(content: Text(message)));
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
        title: Text(
          listing == null ? l10n.adminDashboardTitle : localized(listing.title, listing.titleEn, l10n.localeName),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.administrator,
        builder: (context) => ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          children: [
            CenteredContent(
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
    final dateFormat = DateFormat.yMMMd(locale);
    final submitted = listing.submittedAt;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [ListingStatusBadge(status: listing.status), TripBadge(label: listing.category.label(l10n))],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          localized(listing.title, listing.titleEn, locale),
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        if (listing.titleEn != null && locale != 'en') Text(listing.titleEn!, textDirection: TextDirection.ltr),
        const SizedBox(height: AppSpacing.xs),
        IconLabel(icon: Icons.place_outlined, text: localized(listing.marinaName, listing.marinaNameEn, locale)),
        if (submitted != null) ...[
          const SizedBox(height: AppSpacing.xs),
          IconLabel(icon: Icons.event_outlined, text: l10n.submittedOn(dateFormat.format(submitted.toLocal()))),
        ],
      ],
    );
    final decision = SectionCard(
      title: l10n.decisionTitle,
      child: _Decision(
        listing: listing,
        busy: _busy,
        failure: _failedAction == _listingAction ? _failure : null,
        onApprove: () => _approveListing(listing),
        onReject: () => _rejectListing(listing),
      ),
    );
    final documents = SectionCard(
      title: l10n.requiredDocumentsTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.reviewDisclaimer, style: textTheme.bodySmall?.copyWith(color: AppColors.muted)),
          for (final document in listing.documents)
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
      ),
    );
    final operator = SectionCard(
      title: l10n.operatorTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Line(label: l10n.businessNameLabel, value: localized(listing.businessName, listing.businessNameEn, locale)),
          _Line(label: l10n.ownerNameLabel, value: listing.ownerName),
          if (listing.contactNumber != null)
            _Line(label: l10n.contactNumberLabel, value: listing.contactNumber!, ltr: true),
        ],
      ),
    );
    final facts = FactList(
      facts: [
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
      ],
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
    final history = SectionCard(title: l10n.historyTitle, child: _History(events: listing.history));

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.desktop) {
          return SpacedColumn(
            children: [
              heading,
              decision,
              documents,
              operator,
              facts,
              if (about != null) about,
              if (boat != null) boat,
              history,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: SpacedColumn(
                children: [heading, operator, facts, if (about != null) about, if (boat != null) boat],
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(flex: 3, child: SpacedColumn(children: [decision, documents, history])),
          ],
        );
      },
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.muted))),
          Expanded(
            flex: 2,
            child: Text(value, textDirection: ltr ? TextDirection.ltr : null, style: Theme.of(context).textTheme.titleSmall),
          ),
        ],
      ),
    );
  }
}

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (last != null) ...[
          Text(l10n.lastReviewTitle, style: textTheme.titleSmall),
          Text(
            '${last.decision.label(l10n)} · '
            '${l10n.reviewedByOn(last.reviewerName, DateFormat.yMMMd(l10n.localeName).format(last.reviewedAt.toLocal()))}',
            style: TextStyle(color: last.decision == ReviewDecision.approved ? _approvedColor : AppColors.error),
          ),
          if (last.note != null) Text(last.note!),
          const SizedBox(height: AppSpacing.md),
        ],
        if (!listing.isPending)
          NoticeBanner(message: l10n.reviewNotAvailable)
        else ...[
          for (final blocker in listing.approvalBlockers)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 18, color: AppColors.gold),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: Text(blocker.label(l10n))),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton.icon(
            onPressed: idle && listing.canApprove ? onApprove : null,
            style: FilledButton.styleFrom(backgroundColor: _approvedColor),
            icon: const Icon(Icons.verified_outlined),
            label: Text(l10n.approveListing),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: idle ? onReject : null,
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
            icon: const Icon(Icons.block),
            label: Text(l10n.rejectListing),
          ),
        ],
        if (busy == _listingAction) ...[
          const SizedBox(height: AppSpacing.sm),
          const LinearProgressIndicator(minHeight: 2),
        ],
        if (failure != null) ...[
          const SizedBox(height: AppSpacing.sm),
          FormErrorText(message: failure!),
        ],
      ],
    );
  }
}

(IconData, Color) _resultStyle(CheckResult result) => switch (result) {
      CheckResult.passed => (Icons.check_circle_outline, _approvedColor),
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
      if (document.hasFile) document.fileName!,
      if (document.hasFile && document.sizeBytes != null) formatFileSize(document.sizeBytes!, l10n),
      if (document.hasFile && uploadedAt != null) l10n.documentUploadedOn(dateFormat.format(uploadedAt.toLocal())),
    ];
    final canApprove = canDecide &&
        document.hasFile &&
        document.status != DocumentReviewStatus.approved &&
        document.formatChecks != CheckResult.failed;
    final canReject = canDecide && document.hasFile && document.status != DocumentReviewStatus.rejected;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(document.type.label(l10n), style: textTheme.titleSmall),
                    Text(
                      document.hasFile ? adminDocumentStatus(document.status, l10n) : l10n.documentNotUploaded,
                      style: textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600),
                    ),
                    for (final line in details)
                      Text(line, style: textTheme.bodySmall, overflow: TextOverflow.ellipsis, maxLines: 2),
                    if (reviewedAt != null && document.reviewerName != null)
                      Text(
                        l10n.reviewedByOn(document.reviewerName!, dateFormat.format(reviewedAt.toLocal())),
                        style: textTheme.bodySmall,
                      ),
                    if (document.reviewNote != null)
                      Text(l10n.documentReviewNote(document.reviewNote!), style: textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Icon(summaryIcon, size: 16, color: summaryColor),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            document.formatChecks.summary(l10n),
                            style: textTheme.bodySmall?.copyWith(color: summaryColor, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    for (final check in document.checks)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: AppSpacing.md, top: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(_resultStyle(check.result).$1, size: 14, color: _resultStyle(check.result).$2),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(child: Text(_checkText(check, document, l10n), style: textTheme.bodySmall)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              if (document.isImage)
                TextButton.icon(
                  onPressed: enabled ? onView : null,
                  icon: const Icon(Icons.visibility_outlined),
                  label: Text(l10n.documentView),
                ),
              if (document.hasFile)
                TextButton.icon(
                  onPressed: enabled ? onDownload : null,
                  icon: const Icon(Icons.download),
                  label: Text(l10n.documentDownload),
                ),
              if (canApprove)
                TextButton.icon(
                  onPressed: enabled ? onApprove : null,
                  style: TextButton.styleFrom(foregroundColor: _approvedColor),
                  icon: const Icon(Icons.task_alt),
                  label: Text(l10n.actionApprove),
                ),
              if (canReject)
                TextButton.icon(
                  onPressed: enabled ? onReject : null,
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  icon: const Icon(Icons.block),
                  label: Text(l10n.actionReject),
                ),
            ],
          ),
          if (busy) const LinearProgressIndicator(minHeight: 2),
          if (failure != null) FormErrorText(message: failure!),
          const Divider(height: AppSpacing.md),
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History({required this.events});

  final List<ReviewEvent> events;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd(l10n.localeName);
    if (events.isEmpty) {
      return Text(l10n.historyEmpty, style: const TextStyle(color: AppColors.muted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final event in events)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  event.decision == ReviewDecision.approved ? Icons.task_alt : Icons.block,
                  size: 18,
                  color: event.decision == ReviewDecision.approved ? _approvedColor : AppColors.error,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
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
                        style: textTheme.titleSmall,
                      ),
                      Text(
                        '${event.decision.label(l10n)} · '
                        '${l10n.reviewedByOn(event.reviewerName, dateFormat.format(event.createdAt.toLocal()))}',
                        style: textTheme.bodySmall,
                      ),
                      if (event.note != null) Text(event.note!, style: textTheme.bodySmall),
                    ],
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
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          maxLength: 1000,
          decoration: InputDecoration(labelText: widget.label),
          validator: (value) => ReasonDialog.validate(value, l10n),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          child: Text(l10n.actionReject),
        ),
      ],
    );
  }
}
