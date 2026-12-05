import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/admin_review.dart';
import '../models/listing_document.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../models/verification.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/auth_fields.dart';
import '../widgets/language_button.dart';
import '../widgets/review_widgets.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';

/// Marks the owner's suspension as the running action; boats use ('boat', id), documents their id.
const _ownerAction = 'owner';

/// The versions worth showing for each document: those waiting or in force, and the newest one when it was
/// rejected or revoked (it tells why nothing is in force). Older refused and superseded versions are history.
List<AdminDocument> currentDocuments(Iterable<AdminDocument> documents) {
  final seen = <(DocumentType, int?, int?)>{};
  final shown = <AdminDocument>[];
  for (final document in documents) {
    final newest = seen.add((document.type, document.boatId, document.captainId));
    if (document.status == DocumentReviewStatus.pendingReview ||
        document.status == DocumentReviewStatus.approved ||
        (newest && document.status != DocumentReviewStatus.superseded)) {
      shown.add(document);
    }
  }
  return shown;
}

/// One boat owner for the administrator: identity, boats, captains, every document waiting or in force, and
/// the decision history. Every verification request opens this screen. The server checks every rule again;
/// the buttons only avoid requests it would refuse.
class AdminOwnerScreen extends StatefulWidget {
  const AdminOwnerScreen({super.key, required this.auth, required this.ownerId, required this.onToggleLanguage});

  final AuthController auth;
  final int ownerId;
  final VoidCallback onToggleLanguage;

  @override
  State<AdminOwnerScreen> createState() => _AdminOwnerScreenState();
}

class _AdminOwnerScreenState extends State<AdminOwnerScreen> with ActionRunner {
  OwnerDetail? _owner;
  Object? _loadError;

  int get _id => widget.ownerId;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<void> reload() async {
    try {
      final owner = await widget.auth.authorized((api, idToken) => api.fetchOwner(idToken, _id));
      if (mounted) {
        setState(() {
          _owner = owner;
          _loadError = null;
        });
      }
    } on Exception catch (error) {
      if (mounted && (_owner == null || (error is ApiException && error.statusCode == 404))) {
        setState(() {
          _owner = null;
          _loadError = error;
        });
      }
    }
  }

  Future<void> _reviewDocument(AdminDocument document, ReviewDecision decision) async {
    final l10n = AppLocalizations.of(context);
    final label = document.type.label(l10n);
    String? note;
    if (decision == ReviewDecision.approved) {
      if (!await confirmAction(l10n.confirmDocumentApproveTitle, l10n.confirmDocumentApproveBody(label), l10n.actionApprove)) {
        return;
      }
    } else {
      final revoke = decision == ReviewDecision.revoked;
      note = await askReason(
        revoke ? l10n.revokeDocumentTitle(label) : l10n.rejectDocumentTitle(label),
        label: l10n.rejectionNoteLabel,
        confirmLabel: revoke ? l10n.actionRevoke : l10n.actionReject,
        hint: revoke ? l10n.revokeDialogHint : null,
      );
      if (note == null) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    await runAction(document.id, () async {
      await widget.auth.authorized(
        (api, idToken) => api.reviewDocument(
          idToken,
          document.id,
          decision: decision,
          note: note,
          expectedVersion: document.version,
        ),
      );
      await reload();
      return switch (decision) {
        ReviewDecision.approved => l10n.documentApprovedMessage,
        ReviewDecision.revoked => l10n.documentRevokedMessage,
        _ => l10n.documentRejectedMessage,
      };
    });
  }

  Future<void> _reviewBoat(Boat boat, ReviewDecision decision) async {
    final l10n = AppLocalizations.of(context);
    String? note;
    if (decision == ReviewDecision.approved) {
      if (!await confirmAction(l10n.confirmBoatApproveTitle, l10n.confirmBoatApproveBody(boat.name), l10n.actionApprove)) {
        return;
      }
    } else {
      note = await askReason(
        l10n.rejectBoatTitle(boat.name),
        label: l10n.rejectionNoteLabel,
        confirmLabel: l10n.actionReject,
      );
      if (note == null) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    await runAction(('boat', boat.id), () async {
      await widget.auth.authorized(
        (api, idToken) =>
            api.reviewBoat(idToken, boat.id, decision: decision, note: note, expectedVersion: boat.version),
      );
      await reload();
      return decision == ReviewDecision.approved ? l10n.boatApprovedMessage : l10n.boatRejectedMessage;
    });
  }

  /// Asks for a suspension reason, or confirms a restore.
  Future<(bool, String?)> _suspensionInput({required bool suspend, required String name}) async {
    final l10n = AppLocalizations.of(context);
    if (!suspend) {
      return (await confirmAction(l10n.confirmRestoreTitle(name), l10n.confirmRestoreBody, l10n.actionRestore), null);
    }
    final reason = await askReason(
      l10n.suspendTitle(name),
      label: l10n.suspensionReasonLabel,
      confirmLabel: l10n.actionSuspend,
      hint: l10n.suspendDialogHint,
    );
    return (reason != null, reason);
  }

  Future<void> _setOwnerSuspension(OwnerDetail owner, {required bool suspend}) async {
    final l10n = AppLocalizations.of(context);
    final (confirmed, reason) = await _suspensionInput(suspend: suspend, name: owner.businessName);
    if (!confirmed || !mounted) {
      return;
    }
    await runAction(_ownerAction, () async {
      final updated = await widget.auth.authorized((api, idToken) => api.setOwnerSuspension(idToken, _id, reason));
      if (mounted) {
        setState(() => _owner = updated);
      }
      return suspend ? l10n.suspendedMessage : l10n.restoredMessage;
    });
  }

  Future<void> _setBoatSuspension(Boat boat, {required bool suspend}) async {
    final l10n = AppLocalizations.of(context);
    final (confirmed, reason) = await _suspensionInput(suspend: suspend, name: boat.name);
    if (!confirmed || !mounted) {
      return;
    }
    await runAction(('boat', boat.id), () async {
      await widget.auth.authorized((api, idToken) => api.setBoatSuspension(idToken, boat.id, reason));
      await reload();
      return suspend ? l10n.suspendedMessage : l10n.restoredMessage;
    });
  }

  Widget _documentCard(AdminDocument document, AppLocalizations l10n) {
    final pending = document.status == DocumentReviewStatus.pendingReview;
    final canApprove = pending && document.hasFile && document.formatChecks != CheckResult.failed;
    Future<Uint8List> fetch() => widget.auth.authorized((api, idToken) => api.downloadAdminDocument(idToken, document.id));
    return DocumentReviewCard(
      document: document,
      title: document.captainName == null
          ? document.type.label(l10n)
          : '${document.type.label(l10n)} · ${document.captainName}',
      busy: busy == document.id,
      enabled: busy == null,
      failure: failureOf(document.id),
      onView: () => viewDocument(document.id, document.fileName!, fetch),
      onDownload: () => downloadDocument(document.id, document.fileName!, document.contentType!, fetch),
      onApprove: canApprove ? () => _reviewDocument(document, ReviewDecision.approved) : null,
      onReject: pending ? () => _reviewDocument(document, ReviewDecision.rejected) : null,
      onRevoke: document.status == DocumentReviewStatus.approved
          ? () => _reviewDocument(document, ReviewDecision.revoked)
          : null,
    );
  }

  String _describe(ReviewEvent event, OwnerDetail owner, AppLocalizations l10n) {
    final boatName = owner.registeredBoats.where((boat) => boat.id == event.boatId).firstOrNull?.name;
    final type = event.documentType;
    if (type != null) {
      final subject = boatName ??
          owner.documents.where((document) => document.id == event.documentId).firstOrNull?.captainName;
      return subject == null ? type.label(l10n) : '${type.label(l10n)} · $subject';
    }
    if (event.listingId != null) {
      return l10n.historyListing(event.listingId!);
    }
    return event.boatId != null ? l10n.historyBoat(boatName ?? '#${event.boatId}') : l10n.historyOwner;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final owner = _owner;
    return Scaffold(
      appBar: AppBar(
        title: Text(owner?.businessName ?? l10n.ownerReviewTitle, overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.administrator,
        builder: (context) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            children: [
              AdminContent(
                child: owner != null
                    ? _content(owner, l10n)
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
      ),
    );
  }

  Widget _content(OwnerDetail owner, AppLocalizations l10n) {
    final documents = currentDocuments(owner.documents);
    final identity = [for (final document in documents) if (document.type == DocumentType.ownerId) document];
    final captainDocuments = [
      for (final document in documents) if (document.type == DocumentType.captainLicense) document,
    ];
    final waiting = owner.waiting.length + owner.registeredBoats.where((boat) => boat.detailsPending).length;
    return Spaced(
      children: [
        _OwnerHeader(
          owner: owner,
          waiting: waiting,
          busy: busy == _ownerAction,
          enabled: busy == null,
          failure: failureOf(_ownerAction),
          onSuspend: () => _setOwnerSuspension(owner, suspend: true),
          onRestore: () => _setOwnerSuspension(owner, suspend: false),
        ),
        InfoNote(message: l10n.reviewDisclaimer, icon: Icons.policy_outlined),
        ReviewSection(
          icon: Icons.badge_outlined,
          title: l10n.identityTitle,
          child: identity.isEmpty
              ? Text(l10n.noDocumentYet, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.muted))
              : Spaced(gap: AppSpacing.md - 4, children: [for (final document in identity) _documentCard(document, l10n)]),
        ),
        ReviewSection(
          icon: Icons.directions_boat_outlined,
          title: l10n.boatsTitle,
          child: owner.registeredBoats.isEmpty
              ? Text(l10n.noBoatsYet, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.muted))
              : Spaced(
                  gap: AppSpacing.md,
                  children: [
                    for (final boat in owner.registeredBoats)
                      _BoatReview(
                        boat: boat,
                        busy: busy == ('boat', boat.id),
                        enabled: busy == null,
                        failure: failureOf(('boat', boat.id)),
                        onApprove: () => _reviewBoat(boat, ReviewDecision.approved),
                        onReject: () => _reviewBoat(boat, ReviewDecision.rejected),
                        onSuspend: () => _setBoatSuspension(boat, suspend: true),
                        onRestore: () => _setBoatSuspension(boat, suspend: false),
                        documents: [
                          for (final document in documents)
                            if (document.boatId == boat.id) _documentCard(document, l10n),
                        ],
                      ),
                  ],
                ),
        ),
        ReviewSection(
          icon: Icons.person_pin_outlined,
          title: l10n.captainsTitle,
          child: Spaced(
            gap: AppSpacing.md - 4,
            children: [
              if (owner.registeredCaptains.isEmpty)
                Text(l10n.noCaptainsYet, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.muted)),
              for (final captain in owner.registeredCaptains) _CaptainLine(captain: captain),
              for (final document in captainDocuments) _documentCard(document, l10n),
            ],
          ),
        ),
        ReviewSection(
          icon: Icons.history,
          title: l10n.historyTitle,
          child: ReviewHistory(events: owner.history, describe: (event) => _describe(event, owner, l10n)),
        ),
      ],
    );
  }
}

class _OwnerHeader extends StatelessWidget {
  const _OwnerHeader({
    required this.owner,
    required this.waiting,
    required this.busy,
    required this.enabled,
    required this.failure,
    required this.onSuspend,
    required this.onRestore,
  });

  final OwnerDetail owner;
  final int waiting;
  final bool busy;
  final bool enabled;
  final String? failure;
  final VoidCallback onSuspend;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final (icon, color) = owner.status.style;
    final suspended = owner.status == OwnerStatus.suspended;
    return AdminSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              StatusPill(label: owner.status.label(l10n), icon: icon, color: color),
              if (waiting > 0)
                StatusPill(label: l10n.waitingCount(waiting), icon: Icons.hourglass_top, color: AppColors.gold),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            localized(owner.businessName, owner.businessNameEn, l10n.localeName),
            style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: AppSpacing.sm),
          InfoLine(label: l10n.ownerNameLabel, value: owner.ownerName),
          if (owner.contactNumber != null)
            InfoLine(label: l10n.contactNumberLabel, value: owner.contactNumber!, ltr: true),
          Text(
            l10n.ownerCounts(owner.boats, owner.captains, owner.publishedListings),
            style: textTheme.bodyLarge?.copyWith(color: AppColors.muted),
          ),
          if (owner.suspensionNote != null) ...[
            const SizedBox(height: AppSpacing.md - 4),
            NoteBox(text: l10n.suspensionNote(owner.suspensionNote!), color: AppColors.error),
          ],
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: suspended
                ? FilledButton.icon(
                    onPressed: enabled ? onRestore : null,
                    icon: const Icon(Icons.restore),
                    label: Text(l10n.restoreOwner),
                  )
                : OutlinedButton.icon(
                    onPressed: enabled ? onSuspend : null,
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                    icon: const Icon(Icons.pause_circle_outline),
                    label: Text(l10n.suspendOwner),
                  ),
          ),
          if (busy) ...[const SizedBox(height: AppSpacing.md - 4), const LinearProgressIndicator(minHeight: 3)],
          if (failure != null) ...[const SizedBox(height: AppSpacing.sm), FormErrorText(message: failure!)],
        ],
      ),
    );
  }
}

/// A boat with its details decision, suspension and documents.
class _BoatReview extends StatelessWidget {
  const _BoatReview({
    required this.boat,
    required this.busy,
    required this.enabled,
    required this.failure,
    required this.onApprove,
    required this.onReject,
    required this.onSuspend,
    required this.onRestore,
    required this.documents,
  });

  final Boat boat;
  final bool busy;
  final bool enabled;
  final String? failure;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onSuspend;
  final VoidCallback onRestore;
  final List<Widget> documents;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final (icon, color) = boat.status.style;
    final suspended = boat.status == BoatStatus.suspended;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.md + 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    boat.name,
                    style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                ),
                Flexible(child: StatusPill(label: boat.status.label(l10n), icon: icon, color: color)),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            FactRow(icon: Icons.tag, label: l10n.registrationNumberLabel, value: boat.registrationNumber),
            FactRow(icon: Icons.people_outline, label: l10n.capacityLabel, value: l10n.passengers(boat.capacity)),
            if (boat.details != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(boat.details!, style: textTheme.bodyLarge),
            ],
            if (boat.reviewNote != null) ...[
              const SizedBox(height: AppSpacing.sm),
              NoteBox(text: l10n.documentReviewNote(boat.reviewNote!)),
            ],
            if (boat.suspensionNote != null) ...[
              const SizedBox(height: AppSpacing.sm),
              NoteBox(text: l10n.suspensionNote(boat.suspensionNote!), color: AppColors.error),
            ],
            const SizedBox(height: AppSpacing.md - 4),
            if (boat.detailsPending) ...[
              InfoNote(message: l10n.boatDetailsWaiting, icon: Icons.hourglass_top, color: AppColors.gold, background: AppColors.goldSoft),
              const SizedBox(height: AppSpacing.sm),
              DecisionButtons(
                children: [
                  OutlinedButton.icon(
                    onPressed: enabled ? onReject : null,
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size(0, 48)),
                    icon: const Icon(Icons.block),
                    label: Text(l10n.actionReject),
                  ),
                  FilledButton.icon(
                    onPressed: enabled ? onApprove : null,
                    style: FilledButton.styleFrom(backgroundColor: AppColors.success, minimumSize: const Size(0, 48)),
                    icon: const Icon(Icons.task_alt),
                    label: Text(l10n.actionApprove),
                  ),
                ],
              ),
            ],
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: enabled ? (suspended ? onRestore : onSuspend) : null,
                style: TextButton.styleFrom(
                  foregroundColor: suspended ? AppColors.teal : AppColors.error,
                  minimumSize: const Size(48, 48),
                ),
                icon: Icon(suspended ? Icons.restore : Icons.pause_circle_outline),
                label: Text(suspended ? l10n.restoreBoat : l10n.suspendBoat),
              ),
            ),
            if (busy) const LinearProgressIndicator(minHeight: 3),
            if (failure != null) FormErrorText(message: failure!),
            for (final document in documents) ...[const SizedBox(height: AppSpacing.md - 4), document],
          ],
        ),
      ),
    );
  }
}

class _CaptainLine extends StatelessWidget {
  const _CaptainLine({required this.captain});

  final Captain captain;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, color) = captain.status.style;
    return Row(
      children: [
        const Icon(Icons.person_outline, color: AppColors.teal),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            captain.isOwner ? l10n.captainIsOwner(captain.fullName) : captain.fullName,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppColors.ink),
          ),
        ),
        Flexible(child: StatusPill(label: captain.status.label(l10n), icon: icon, color: color)),
      ],
    );
  }
}
