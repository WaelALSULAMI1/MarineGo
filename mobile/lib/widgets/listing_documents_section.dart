import 'dart:typed_data';

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/listing_document.dart';
import '../models/owner_listing.dart';
import '../services/auth_controller.dart';
import '../services/document_files.dart';
import '../theme/app_theme.dart';
import 'auth_fields.dart';
import 'notice_banner.dart';

/// Shows an image document in a zoomable dialog. PDF files are downloaded instead.
Future<void> showDocumentPreview(BuildContext context, String fileName, Uint8List image) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(fileName, style: Theme.of(context).textTheme.titleMedium),
          ),
          Flexible(
            child: InteractiveViewer(
              child: Image.memory(
                image,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(AppLocalizations.of(context).documentPreviewUnavailable),
                ),
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
        ],
      ),
    ),
  );
}

/// Icon and colour for a document's review state; a missing file looks the same as no document.
(IconData, Color) documentStatusStyle(DocumentReviewStatus? status, {required bool hasFile}) {
  if (status == null || !hasFile) {
    return (Icons.upload_file, AppColors.muted);
  }
  return switch (status) {
    DocumentReviewStatus.pendingReview => (Icons.hourglass_top, AppColors.gold),
    DocumentReviewStatus.approved => (Icons.task_alt, const Color(0xFF0B7A5B)),
    DocumentReviewStatus.rejected || DocumentReviewStatus.formatInvalid => (Icons.error_outline, AppColors.error),
  };
}

/// The listing's documents: one row per required type, with upload, replace, view, download and delete.
/// Changes are only offered while the server allows editing the listing (draft or rejected).
class ListingDocumentsSection extends StatefulWidget {
  const ListingDocumentsSection({super.key, required this.auth, required this.listing, required this.onChanged});

  final AuthController auth;
  final OwnerListing listing;

  /// Called after a document was added, replaced or deleted, so the listing (and its submit action) can reload.
  final VoidCallback onChanged;

  @override
  State<ListingDocumentsSection> createState() => _ListingDocumentsSectionState();
}

class _ListingDocumentsSectionState extends State<ListingDocumentsSection> {
  late Future<List<ListingDocument>> _documents = _load();

  /// The document being uploaded, downloaded or deleted. Only one operation runs at a time.
  DocumentType? _busy;
  String? _error;
  String? _success;

  int get _id => widget.listing.id;

  bool get _canChange => widget.listing.can(ListingAction.edit);

  Future<List<ListingDocument>> _load() =>
      widget.auth.authorized((api, idToken) => api.fetchListingDocuments(idToken, _id));

  void _reload() {
    setState(() {
      _documents = _load();
    });
  }

  void _show({String? error, String? success}) {
    setState(() {
      _error = error;
      _success = success;
    });
  }

  /// Runs [action] for [type] while showing progress and blocking other document actions.
  Future<void> _run(DocumentType type, Future<String?> Function() action) async {
    if (_busy != null) {
      return;
    }
    setState(() {
      _busy = type;
      _error = null;
      _success = null;
    });
    final l10n = AppLocalizations.of(context);
    try {
      final message = await action();
      if (mounted && message != null) {
        _show(success: message);
      }
    } on Exception catch (error) {
      if (mounted) {
        _show(error: documentFailureText(error, l10n));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = null);
      }
    }
  }

  Future<void> _upload(DocumentType type, ListingDocument? existing) async {
    if (_busy != null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final chosen = await DocumentFiles.pick();
    if (chosen == null || !mounted) {
      return;
    }
    final size = chosen.size;
    if (size != null && size > DocumentLimits.maxBytes) {
      _show(error: documentFileErrorText(DocumentFileError.tooLarge, l10n));
      return;
    }
    final (file, problem) = checkDocumentFile(chosen.name, await chosen.readBytes());
    if (!mounted) {
      return;
    }
    if (file == null) {
      _show(error: documentFileErrorText(problem!, l10n));
      return;
    }
    final confirmed = await showDialog<_UploadChoice>(
      context: context,
      builder: (context) => _UploadDialog(type: type, file: file, replacing: existing != null),
    );
    if (confirmed == null || !mounted) {
      return;
    }
    await _run(type, () async {
      await widget.auth.authorized(
        (api, idToken) => api.uploadDocument(idToken, _id, type, file, expiryDate: confirmed.expiryDate),
      );
      _reload();
      widget.onChanged();
      return existing == null ? l10n.documentUploaded : l10n.documentReplaced;
    });
  }

  Future<void> _delete(DocumentType type) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.confirmDocumentDeleteTitle),
        content: Text(l10n.confirmDocumentDeleteBody(type.label(l10n))),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.cancel)),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(l10n.documentDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _run(type, () async {
      await widget.auth.authorized((api, idToken) => api.deleteDocument(idToken, _id, type));
      _reload();
      widget.onChanged();
      return l10n.documentDeleted;
    });
  }

  Future<Uint8List> _fetchFile(DocumentType type) =>
      widget.auth.authorized((api, idToken) => api.downloadDocument(idToken, _id, type));

  Future<void> _download(ListingDocument document) async {
    final l10n = AppLocalizations.of(context);
    await _run(document.type, () async {
      final bytes = await _fetchFile(document.type);
      final saved = await DocumentFiles.save(document.fileName!, bytes, document.contentType!);
      return saved ? l10n.documentSaved : null;
    });
  }

  Future<void> _view(ListingDocument document) async {
    Uint8List? bytes;
    await _run(document.type, () async {
      bytes = await _fetchFile(document.type);
      return null;
    });
    final image = bytes;
    if (image == null || !mounted) {
      return;
    }
    await showDocumentPreview(context, document.fileName!, image);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.documentsTitle, style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.documentsReviewNote, style: textTheme.bodySmall?.copyWith(color: AppColors.muted)),
            const SizedBox(height: AppSpacing.sm),
            // Showcase listings already explain they are read-only in the status card.
            if (!_canChange && !widget.listing.isShowcase)
              NoticeBanner(message: l10n.documentsLockedNotice)
            else if (_canChange)
              Text(
                l10n.documentsFormatsHint(DocumentLimits.maxBytes ~/ (1024 * 1024)),
                style: textTheme.bodySmall,
              ),
            FutureBuilder<List<ListingDocument>>(
              future: _documents,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FormErrorText(message: l10n.documentsLoadFailed),
                        TextButton(onPressed: _reload, child: Text(l10n.retry)),
                      ],
                    ),
                  );
                }
                final byType = {for (final document in snapshot.requireData) document.type: document};
                return Column(
                  children: [
                    for (final type in DocumentType.values)
                      _DocumentRow(
                        type: type,
                        document: byType[type],
                        canChange: _canChange,
                        busy: _busy == type,
                        enabled: _busy == null,
                        onUpload: () => _upload(type, byType[type]),
                        onDelete: () => _delete(type),
                        onDownload: () => _download(byType[type]!),
                        onView: () => _view(byType[type]!),
                      ),
                  ],
                );
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              FormErrorText(message: _error!),
            ],
            if (_success != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                liveRegion: true,
                child: Text(_success!, style: const TextStyle(color: Color(0xFF0B7A5B))),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DocumentRow extends StatelessWidget {
  const _DocumentRow({
    required this.type,
    required this.document,
    required this.canChange,
    required this.busy,
    required this.enabled,
    required this.onUpload,
    required this.onDelete,
    required this.onDownload,
    required this.onView,
  });

  final DocumentType type;
  final ListingDocument? document;
  final bool canChange;
  final bool busy;
  final bool enabled;
  final VoidCallback onUpload;
  final VoidCallback onDelete;
  final VoidCallback onDownload;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final current = document;
    final hasFile = current != null && current.hasFile;
    final (icon, color) = documentStatusStyle(current?.status, hasFile: hasFile);
    final dateFormat = DateFormat.yMMMd(l10n.localeName);
    final details = [
      if (hasFile) current.fileName!,
      if (hasFile && current.sizeBytes != null) formatFileSize(current.sizeBytes!, l10n),
      if (current?.expiryDate != null) l10n.documentExpires(dateFormat.format(current!.expiryDate!)),
      if (hasFile) l10n.documentUploadedOn(dateFormat.format(current.uploadedAt.toLocal())),
    ];
    final isImage = hasFile && current.contentType != 'application/pdf';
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
                    Text(type.label(l10n), style: textTheme.titleSmall),
                    Text(
                      hasFile ? current.status.label(l10n) : l10n.documentNotUploaded,
                      style: textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600),
                    ),
                    for (final line in details)
                      Text(line, style: textTheme.bodySmall, overflow: TextOverflow.ellipsis, maxLines: 2),
                    if (hasFile && current.reviewNote != null)
                      Text(
                        l10n.documentReviewNote(current.reviewNote!),
                        style: textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              if (canChange)
                TextButton.icon(
                  onPressed: enabled ? onUpload : null,
                  icon: Icon(hasFile ? Icons.sync : Icons.upload),
                  label: Text(hasFile ? l10n.documentReplace : l10n.documentUpload),
                ),
              if (isImage)
                TextButton.icon(
                  onPressed: enabled ? onView : null,
                  icon: const Icon(Icons.visibility_outlined),
                  label: Text(l10n.documentView),
                ),
              if (hasFile)
                TextButton.icon(
                  onPressed: enabled ? onDownload : null,
                  icon: const Icon(Icons.download),
                  label: Text(l10n.documentDownload),
                ),
              if (canChange && current != null)
                TextButton.icon(
                  onPressed: enabled ? onDelete : null,
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(l10n.documentDelete),
                ),
            ],
          ),
          if (busy) const LinearProgressIndicator(minHeight: 2),
          const Divider(height: AppSpacing.md),
        ],
      ),
    );
  }
}

class _UploadChoice {
  const _UploadChoice(this.expiryDate);

  final DateTime? expiryDate;
}

/// Confirms the chosen file and asks for the optional expiry date printed on the document.
class _UploadDialog extends StatefulWidget {
  const _UploadDialog({required this.type, required this.file, required this.replacing});

  final DocumentType type;
  final PickedDocument file;
  final bool replacing;

  @override
  State<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends State<_UploadDialog> {
  DateTime? _expiry;

  Future<void> _chooseExpiry() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry ?? today.add(const Duration(days: 365)),
      firstDate: today,
      lastDate: today.add(const Duration(days: 20 * 365)),
    );
    if (picked != null && mounted) {
      setState(() => _expiry = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expiry = _expiry;
    return AlertDialog(
      title: Text(widget.type.label(l10n)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.file.name, style: Theme.of(context).textTheme.titleSmall),
          Text(formatFileSize(widget.file.bytes.length, l10n)),
          const SizedBox(height: AppSpacing.md),
          Text(l10n.documentExpiryLabel),
          TextButton.icon(
            onPressed: _chooseExpiry,
            icon: const Icon(Icons.event),
            label: Text(
              expiry == null ? l10n.documentChooseExpiry : DateFormat.yMMMd(l10n.localeName).format(expiry),
            ),
          ),
          if (widget.replacing) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.documentReplaceNote, style: const TextStyle(color: AppColors.muted)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_UploadChoice(expiry)),
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          child: Text(widget.replacing ? l10n.documentReplace : l10n.documentUpload),
        ),
      ],
    );
  }
}
