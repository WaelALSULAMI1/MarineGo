import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/listing_document.dart';
import '../theme/app_theme.dart';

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
    DocumentReviewStatus.rejected ||
    DocumentReviewStatus.formatInvalid ||
    DocumentReviewStatus.revoked =>
      (Icons.error_outline, AppColors.error),
    DocumentReviewStatus.superseded => (Icons.history, AppColors.muted),
  };
}
