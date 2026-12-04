import 'dart:typed_data';

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/listing_document.dart';
import '../models/user_profile.dart';
import '../models/verification.dart';
import '../services/auth_controller.dart';
import '../services/document_files.dart';
import '../services/listing_validators.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/auth_fields.dart';
import '../widgets/centered_content.dart';
import '../widgets/document_preview.dart';
import '../widgets/language_button.dart';
import '../widgets/review_widgets.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';

/// A chosen file that cannot be uploaded; shown like a server refusal, next to its document.
class DocumentFileProblem implements Exception {
  const DocumentFileProblem(this.error);

  final DocumentFileError error;
}

/// Reads and checks a file the owner chooses. Null when they cancel.
Future<PickedDocument?> pickDocument() async {
  final chosen = await DocumentFiles.pick();
  if (chosen == null) {
    return null;
  }
  final size = chosen.size;
  if (size != null && size > DocumentLimits.maxBytes) {
    throw const DocumentFileProblem(DocumentFileError.tooLarge);
  }
  final (document, error) = checkDocumentFile(chosen.name, await chosen.readBytes());
  if (error != null) {
    throw DocumentFileProblem(error);
  }
  return document;
}

class _Data {
  const _Data(this.summary, this.documents, this.boats, this.captains);

  final OwnerSummary summary;
  final List<OwnerDocument> documents;
  final List<Boat> boats;
  final List<Captain> captains;

  List<OwnerDocument> versionsOf({DocumentType? type, int? boatId, int? captainId}) => [
        for (final document in documents)
          if ((type == null || document.type == type) && document.belongsTo(boatId: boatId, captainId: captainId))
            document,
      ];
}

/// "My Verification": the owner's national ID, boats and captains with their documents. Trips can be
/// published once the owner, the trip's boat and its captain are verified by a MarineGo administrator.
class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key, required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> with ActionRunner {
  _Data? _data;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<void> reload() async {
    try {
      final summary = widget.auth.ownerSummary();
      final documents = widget.auth.authorized((api, idToken) => api.fetchOwnerDocuments(idToken));
      final boats = widget.auth.authorized((api, idToken) => api.fetchBoats(idToken));
      final captains = widget.auth.authorized((api, idToken) => api.fetchCaptains(idToken));
      final data = _Data(await summary, await documents, await boats, await captains);
      if (mounted) {
        setState(() {
          _data = data;
          _loadError = null;
        });
      }
    } on Exception catch (error) {
      if (mounted && _data == null) {
        setState(() => _loadError = error);
      }
    }
  }

  @override
  String failureText(Object error, AppLocalizations l10n) =>
      error is DocumentFileProblem ? documentFileErrorText(error.error, l10n) : verificationFailureText(error, l10n);

  Future<void> _upload(Object key, DocumentType type, {int? boatId, int? captainId}) async {
    final l10n = AppLocalizations.of(context);
    PickedDocument? file;
    await runAction(key, () async {
      file = await pickDocument();
      return null;
    });
    final picked = file;
    if (picked == null || !mounted) {
      return;
    }
    final choice = await showDialog<_UploadChoice>(
      context: context,
      builder: (context) => _UploadDialog(title: type.label(l10n), fileName: picked.name),
    );
    if (choice == null || !mounted) {
      return;
    }
    await runAction(key, () async {
      await widget.auth.authorized(
        (api, idToken) => api.uploadOwnerDocument(
          idToken,
          type,
          picked,
          boatId: boatId,
          captainId: captainId,
          expiryDate: choice.expiryDate,
        ),
      );
      await reload();
      return l10n.documentSentForReview;
    });
  }

  Future<void> _withdraw(Object key, OwnerDocument document) async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmAction(l10n.withdrawDocumentTitle, l10n.withdrawDocumentBody, l10n.withdrawDocument) ||
        !mounted) {
      return;
    }
    await runAction(key, () async {
      await widget.auth.authorized((api, idToken) => api.withdrawOwnerDocument(idToken, document.id));
      await reload();
      return l10n.documentWithdrawnMessage;
    });
  }

  Future<Uint8List> _file(OwnerDocument document) =>
      widget.auth.authorized((api, idToken) => api.downloadOwnerDocument(idToken, document.id));

  Future<void> _editBoat([Boat? boat]) async {
    final l10n = AppLocalizations.of(context);
    final draft = await showDialog<BoatDraft>(context: context, builder: (context) => _BoatDialog(boat: boat));
    if (draft == null || !mounted) {
      return;
    }
    await runAction(('boat', boat?.id), () async {
      await widget.auth.authorized((api, idToken) => api.saveBoat(idToken, draft, id: boat?.id));
      await reload();
      return boat == null ? l10n.boatAddedMessage : l10n.boatSavedMessage;
    });
  }

  Future<void> _archiveBoat(Boat boat) async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmAction(l10n.archiveBoatTitle(boat.name), l10n.archiveFleetBody, l10n.actionArchive) || !mounted) {
      return;
    }
    await runAction(('boat', boat.id), () async {
      await widget.auth.authorized((api, idToken) => api.archiveBoat(idToken, boat.id));
      await reload();
      return l10n.archivedMessage;
    });
  }

  Future<void> _addCaptain(bool canBeOwner) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<_CaptainChoice>(
      context: context,
      builder: (context) => _CaptainDialog(canBeOwner: canBeOwner),
    );
    if (choice == null || !mounted) {
      return;
    }
    await runAction(('captain', null), () async {
      await widget.auth.authorized((api, idToken) => api.addCaptain(idToken, fullName: choice.fullName));
      await reload();
      return l10n.captainAddedMessage;
    });
  }

  Future<void> _archiveCaptain(Captain captain) async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmAction(l10n.archiveCaptainTitle(captain.fullName), l10n.archiveFleetBody, l10n.actionArchive) ||
        !mounted) {
      return;
    }
    await runAction(('captain', captain.id), () async {
      await widget.auth.authorized((api, idToken) => api.archiveCaptain(idToken, captain.id));
      await reload();
      return l10n.archivedMessage;
    });
  }

  Widget _slot(_Data data, DocumentType type, {int? boatId, int? captainId}) {
    final key = (type, boatId, captainId);
    return DocumentSlot(
      title: type.label(AppLocalizations.of(context)),
      versions: data.versionsOf(type: type, boatId: boatId, captainId: captainId),
      busy: busy == key,
      enabled: busy == null,
      failure: failureOf(key),
      onUpload: () => _upload(key, type, boatId: boatId, captainId: captainId),
      onWithdraw: (document) => _withdraw(key, document),
      onView: (document) => viewDocument(key, document.fileName, () => _file(document)),
      onDownload: (document) => downloadDocument(key, document.fileName, document.contentType, () => _file(document)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.verificationTitle, overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.boatOwner,
        builder: (context) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            children: [
              CenteredContent(
                child: data != null
                    ? _content(data, l10n)
                    : _loadError == null
                        ? StatusMessage.loading(message: l10n.loadingVerification)
                        : StatusMessage(
                            icon: Icons.cloud_off_outlined,
                            title: l10n.verificationLoadFailed,
                            message: listingFailureText(_loadError!, l10n),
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

  Widget _content(_Data data, AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    final status = data.summary.verificationStatus;
    final (icon, color) = status.style;
    final hasOwnerCaptain = data.captains.any((captain) => captain.isOwner);
    final muted = textTheme.bodyLarge?.copyWith(color: AppColors.muted);
    return Spaced(
      children: [
        AdminSurface(
          accent: color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 28),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.verificationStatusLine(status.label(l10n)),
                      style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(status.hint(l10n), style: textTheme.bodyLarge),
              const SizedBox(height: AppSpacing.md - 4),
              InfoNote(message: l10n.verificationRequirements, icon: Icons.checklist_outlined),
            ],
          ),
        ),
        ReviewSection(
          icon: Icons.badge_outlined,
          title: l10n.identityTitle,
          child: _slot(data, DocumentType.ownerId),
        ),
        ReviewSection(
          icon: Icons.directions_boat_outlined,
          title: l10n.boatsTitle,
          trailing: TextButton.icon(
            onPressed: busy == null ? _editBoat : null,
            icon: const Icon(Icons.add),
            label: Text(l10n.addBoat),
          ),
          child: Spaced(
            gap: AppSpacing.md,
            children: [
              if (data.boats.isEmpty) Text(l10n.noBoatsYet, style: muted),
              if (failureOf(('boat', null)) case final failure?) FormErrorText(message: failure),
              for (final boat in data.boats)
                _OwnerBoat(
                  boat: boat,
                  busy: busy == ('boat', boat.id),
                  enabled: busy == null,
                  failure: failureOf(('boat', boat.id)),
                  onEdit: () => _editBoat(boat),
                  onArchive: () => _archiveBoat(boat),
                  documents: [
                    _slot(data, DocumentType.boatLicense, boatId: boat.id),
                    _slot(data, DocumentType.boatRegistration, boatId: boat.id),
                  ],
                ),
            ],
          ),
        ),
        ReviewSection(
          icon: Icons.person_pin_outlined,
          title: l10n.captainsTitle,
          trailing: TextButton.icon(
            onPressed: busy == null ? () => _addCaptain(!hasOwnerCaptain) : null,
            icon: const Icon(Icons.add),
            label: Text(l10n.addCaptain),
          ),
          child: Spaced(
            gap: AppSpacing.md,
            children: [
              if (data.captains.isEmpty) Text(l10n.noCaptainsYet, style: muted),
              if (failureOf(('captain', null)) case final failure?) FormErrorText(message: failure),
              for (final captain in data.captains)
                _OwnerCaptain(
                  captain: captain,
                  busy: busy == ('captain', captain.id),
                  enabled: busy == null,
                  failure: failureOf(('captain', captain.id)),
                  onArchive: () => _archiveCaptain(captain),
                  license: _slot(data, DocumentType.captainLicense, captainId: captain.id),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

extension on OwnerStatus {
  String hint(AppLocalizations l10n) => switch (this) {
        OwnerStatus.unverified => l10n.ownerStatusUnverifiedHint,
        OwnerStatus.pending => l10n.ownerStatusPendingHint,
        OwnerStatus.verified => l10n.ownerStatusVerifiedHint,
        OwnerStatus.expired => l10n.ownerStatusExpiredHint,
        OwnerStatus.rejected => l10n.ownerStatusRejectedHint,
        OwnerStatus.suspended => l10n.ownerStatusSuspendedHint,
      };
}

/// One required document: the version in force, the one waiting for review and the newest refusal, with
/// upload (or renew), withdraw, view and download.
class DocumentSlot extends StatelessWidget {
  const DocumentSlot({
    super.key,
    required this.title,
    required this.versions,
    required this.busy,
    required this.enabled,
    required this.failure,
    required this.onUpload,
    required this.onWithdraw,
    required this.onView,
    required this.onDownload,
  });

  final String title;

  /// Every version, newest first.
  final List<OwnerDocument> versions;
  final bool busy;
  final bool enabled;
  final String? failure;
  final VoidCallback onUpload;
  final ValueChanged<OwnerDocument> onWithdraw;
  final ValueChanged<OwnerDocument> onView;
  final ValueChanged<OwnerDocument> onDownload;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd(l10n.localeName);
    final pending = versions.where((document) => document.status == DocumentReviewStatus.pendingReview).firstOrNull;
    final approved = versions.where((document) => document.status == DocumentReviewStatus.approved).firstOrNull;
    final newest = versions.firstOrNull;
    final refused = newest != null && newest != pending && newest != approved ? newest : null;
    final shown = [pending, approved, refused].nonNulls.toList();

    Widget version(OwnerDocument document) {
      final (icon, color) = documentStatusStyle(document.status, hasFile: true);
      final expiry = document.expiryDate;
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusPill(label: document.status.label(l10n), icon: icon, color: color),
                Text(document.fileName, style: textTheme.bodyMedium?.copyWith(color: AppColors.ink)),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [
                l10n.documentUploadedOn(dateFormat.format(document.uploadedAt.toLocal())),
                if (expiry != null) l10n.documentExpiresOn(dateFormat.format(expiry)),
              ].join(' · '),
              style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            if (document.reviewNote != null) ...[
              const SizedBox(height: AppSpacing.xs),
              NoteBox(text: l10n.documentReviewNote(document.reviewNote!), color: AppColors.error),
            ],
            Wrap(
              spacing: AppSpacing.xs,
              children: [
                if (document.contentType != 'application/pdf')
                  TextButton.icon(
                    onPressed: enabled ? () => onView(document) : null,
                    icon: const Icon(Icons.visibility_outlined),
                    label: Text(l10n.documentView),
                  ),
                TextButton.icon(
                  onPressed: enabled ? () => onDownload(document) : null,
                  icon: const Icon(Icons.download),
                  label: Text(l10n.documentDownload),
                ),
                if (document == pending)
                  TextButton.icon(
                    onPressed: enabled ? () => onWithdraw(document) : null,
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    icon: const Icon(Icons.undo),
                    label: Text(l10n.withdrawDocument),
                  ),
              ],
            ),
          ],
        ),
      );
    }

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
            Text(title, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
            if (shown.isEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.documentNotUploaded, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
            ],
            if (pending != null && approved != null) ...[
              const SizedBox(height: AppSpacing.sm),
              InfoNote(message: l10n.renewalWaitingHint, icon: Icons.autorenew),
            ],
            for (final document in shown) version(document),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: enabled ? onUpload : null,
                icon: Icon(shown.isEmpty ? Icons.upload_file : Icons.autorenew),
                label: Text(
                  pending != null
                      ? l10n.replaceWaitingDocument
                      : (approved != null ? l10n.renewDocument : l10n.documentUpload),
                ),
              ),
            ),
            if (busy) ...[const SizedBox(height: AppSpacing.sm), const LinearProgressIndicator(minHeight: 3)],
            if (failure != null) ...[const SizedBox(height: AppSpacing.sm), FormErrorText(message: failure!)],
          ],
        ),
      ),
    );
  }
}

class _OwnerBoat extends StatelessWidget {
  const _OwnerBoat({
    required this.boat,
    required this.busy,
    required this.enabled,
    required this.failure,
    required this.onEdit,
    required this.onArchive,
    required this.documents,
  });

  final Boat boat;
  final bool busy;
  final bool enabled;
  final String? failure;
  final VoidCallback onEdit;
  final VoidCallback onArchive;
  final List<Widget> documents;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final (icon, color) = boat.status.style;
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(AppRadius.md + 2)),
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
            FactRow(icon: Icons.tag, label: l10n.registrationNumberLabel, value: boat.registrationNumber),
            FactRow(icon: Icons.people_outline, label: l10n.capacityLabel, value: l10n.passengers(boat.capacity)),
            if (boat.detailsPending)
              InfoNote(
                message: l10n.boatDetailsWaitingOwner,
                icon: Icons.hourglass_top,
                color: AppColors.gold,
                background: AppColors.goldSoft,
              ),
            if (boat.reviewNote != null) ...[
              const SizedBox(height: AppSpacing.sm),
              NoteBox(text: l10n.documentReviewNote(boat.reviewNote!), color: AppColors.error),
            ],
            if (boat.suspensionNote != null) ...[
              const SizedBox(height: AppSpacing.sm),
              NoteBox(text: l10n.suspensionNote(boat.suspensionNote!), color: AppColors.error),
            ],
            Wrap(
              spacing: AppSpacing.xs,
              children: [
                TextButton.icon(
                  onPressed: enabled ? onEdit : null,
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(l10n.actionEdit),
                ),
                TextButton.icon(
                  onPressed: enabled ? onArchive : null,
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: Text(l10n.actionArchive),
                ),
              ],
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

class _OwnerCaptain extends StatelessWidget {
  const _OwnerCaptain({
    required this.captain,
    required this.busy,
    required this.enabled,
    required this.failure,
    required this.onArchive,
    required this.license,
  });

  final Captain captain;
  final bool busy;
  final bool enabled;
  final String? failure;
  final VoidCallback onArchive;
  final Widget license;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, color) = captain.status.style;
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(AppRadius.md + 2)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    captain.isOwner ? l10n.captainIsOwner(captain.fullName) : captain.fullName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Flexible(child: StatusPill(label: captain.status.label(l10n), icon: icon, color: color)),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: enabled ? onArchive : null,
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                icon: const Icon(Icons.inventory_2_outlined),
                label: Text(l10n.actionArchive),
              ),
            ),
            if (busy) const LinearProgressIndicator(minHeight: 3),
            if (failure != null) FormErrorText(message: failure!),
            const SizedBox(height: AppSpacing.sm),
            license,
          ],
        ),
      ),
    );
  }
}

class _UploadChoice {
  const _UploadChoice(this.expiryDate);

  final DateTime? expiryDate;
}

/// Confirms an upload and asks for the optional expiry date printed on the document.
class _UploadDialog extends StatefulWidget {
  const _UploadDialog({required this.title, required this.fileName});

  final String title;
  final String fileName;

  @override
  State<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends State<_UploadDialog> {
  DateTime? _expiry;

  Future<void> _chooseDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: _expiry ?? today.add(const Duration(days: 365)),
      firstDate: today,
      lastDate: DateTime(today.year + 20, today.month, today.day),
    );
    if (date != null) {
      setState(() => _expiry = date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expiry = _expiry;
    return AlertDialog(
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.fileName, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.expiryDateOptional),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _chooseDate,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(expiry == null ? l10n.chooseDate : DateFormat.yMMMd(l10n.localeName).format(expiry)),
                  ),
                ),
                if (expiry != null)
                  IconButton(
                    onPressed: () => setState(() => _expiry = null),
                    tooltip: l10n.clearDate,
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.uploadReviewHint, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_UploadChoice(_expiry)),
          child: Text(l10n.documentUpload),
        ),
      ],
    );
  }
}

/// Adds a boat or edits one. Changing the name, registration number or capacity sends it back to review.
class _BoatDialog extends StatefulWidget {
  const _BoatDialog({this.boat});

  final Boat? boat;

  @override
  State<_BoatDialog> createState() => _BoatDialogState();
}

class _BoatDialogState extends State<_BoatDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.boat?.name);
  late final _registration = TextEditingController(text: widget.boat?.registrationNumber);
  late final _capacity = TextEditingController(text: widget.boat?.capacity.toString());
  late final _details = TextEditingController(text: widget.boat?.details);

  @override
  void dispose() {
    for (final controller in [_name, _registration, _capacity, _details]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final details = normalizeListingText(_details.text, multiline: true);
    Navigator.of(context).pop(
      BoatDraft(
        name: normalizeListingText(_name.text),
        registrationNumber: normalizeRegistrationNumber(_registration.text),
        capacity: int.parse(normalizeNumber(_capacity.text)),
        details: details.isEmpty ? null : details,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.boat == null ? l10n.addBoat : l10n.editBoat),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, minWidth: 280),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.boat != null) ...[
                  InfoNote(message: l10n.boatEditReviewHint, icon: Icons.info_outline),
                  const SizedBox(height: AppSpacing.md),
                ],
                TextFormField(
                  controller: _name,
                  decoration: InputDecoration(labelText: l10n.boatNameLabel),
                  validator: listingValidator(
                    (value) => validateListingText(value, min: ListingLimits.boatNameMin, max: ListingLimits.boatNameMax),
                    l10n,
                    min: ListingLimits.boatNameMin,
                    max: ListingLimits.boatNameMax,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _registration,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(labelText: l10n.registrationNumberLabel),
                  validator: listingValidator(validateRegistrationNumber, l10n),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _capacity,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l10n.capacityFieldLabel),
                  validator: listingValidator(validateCapacity, l10n),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _details,
                  minLines: 2,
                  maxLines: 5,
                  decoration: InputDecoration(labelText: l10n.boatDetailsLabel, hintText: l10n.boatDetailsHelper),
                  validator: listingValidator(
                    (value) => validateListingText(
                      value,
                      min: ListingLimits.boatDetailsMin,
                      max: ListingLimits.boatDetailsMax,
                      optional: true,
                      multiline: true,
                    ),
                    l10n,
                    min: ListingLimits.boatDetailsMin,
                    max: ListingLimits.boatDetailsMax,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        FilledButton(onPressed: _submit, child: Text(l10n.saveAction)),
      ],
    );
  }
}

class _CaptainChoice {
  const _CaptainChoice(this.fullName);

  /// Null when the owner is the captain.
  final String? fullName;
}

class _CaptainDialog extends StatefulWidget {
  const _CaptainDialog({required this.canBeOwner});

  final bool canBeOwner;

  @override
  State<_CaptainDialog> createState() => _CaptainDialogState();
}

class _CaptainDialogState extends State<_CaptainDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  late bool _isOwner = widget.canBeOwner;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    if (_isOwner) {
      Navigator.of(context).pop(const _CaptainChoice(null));
    } else if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_CaptainChoice(normalizeListingText(_name.text)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.addCaptain),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, minWidth: 280),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.canBeOwner)
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: true, label: Text(l10n.iAmTheCaptain)),
                    ButtonSegment(value: false, label: Text(l10n.anotherCaptain)),
                  ],
                  selected: {_isOwner},
                  onSelectionChanged: (selection) => setState(() => _isOwner = selection.single),
                ),
              if (!_isOwner) ...[
                const SizedBox(height: AppSpacing.md),
                FullNameField(controller: _name, enabled: true, autovalidateMode: AutovalidateMode.onUserInteraction),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(l10n.captainLicenseHint, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        FilledButton(onPressed: _submit, child: Text(l10n.saveAction)),
      ],
    );
  }
}
