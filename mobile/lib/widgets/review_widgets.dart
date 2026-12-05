import 'dart:typed_data';

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/admin_review.dart';
import '../models/listing_document.dart';
import '../services/api_client.dart';
import '../services/document_files.dart';
import '../theme/app_theme.dart';
import 'admin_ui.dart';
import 'auth_fields.dart';
import 'document_preview.dart';
import 'icon_label.dart';

/// The busy state, failure and feedback of a screen's actions. Only one action runs at a time, so nothing is
/// sent twice; a refused action reloads the screen, because what it showed has changed.
mixin ActionRunner<T extends StatefulWidget> on State<T> {
  /// The key of the running action.
  Object? busy;
  Object? _failedAction;
  String? _failure;

  Future<void> reload();

  String failureText(Object error, AppLocalizations l10n) => reviewFailureText(error, l10n);

  /// The failure of the action with [key], shown next to its buttons.
  String? failureOf(Object key) => _failedAction == key ? _failure : null;

  /// Runs [action]; the text it returns is shown as a confirmation.
  Future<void> runAction(Object key, Future<String?> Function() action) async {
    if (busy != null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      busy = key;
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
        _failure = failureText(error, l10n);
        _failedAction = key;
      });
      if (error is ApiException && (error.statusCode == 404 || error.statusCode == 409)) {
        await reload();
      }
    } finally {
      if (mounted) {
        setState(() => busy = null);
      }
    }
  }

  Future<bool> confirmAction(String title, String message, String confirmLabel) async {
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

  Future<String?> askReason(String title, {required String label, required String confirmLabel, String? hint}) {
    return showDialog<String>(
      context: context,
      builder: (context) => ReasonDialog(title: title, label: label, confirmLabel: confirmLabel, hint: hint),
    );
  }

  /// Shows an image document in a preview.
  Future<void> viewDocument(Object key, String fileName, Future<Uint8List> Function() fetch) async {
    Uint8List? bytes;
    await runAction(key, () async {
      bytes = await fetch();
      return null;
    });
    final image = bytes;
    if (image != null && mounted) {
      await showDocumentPreview(context, fileName, image);
    }
  }

  Future<void> downloadDocument(
    Object key,
    String fileName,
    String contentType,
    Future<Uint8List> Function() fetch,
  ) async {
    final l10n = AppLocalizations.of(context);
    await runAction(key, () async {
      final saved = await DocumentFiles.save(fileName, await fetch(), contentType);
      return saved ? l10n.documentSaved : null;
    });
  }
}

/// Children separated by the standard section gap.
class Spaced extends StatelessWidget {
  const Spaced({super.key, required this.children, this.gap = AppSpacing.lg});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) SizedBox(height: gap),
          child,
        ],
      ],
    );
  }
}

class ReviewSection extends StatelessWidget {
  const ReviewSection({super.key, required this.icon, required this.title, required this.child, this.trailing});

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AdminSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(icon: icon, title: title, trailing: trailing),
          const SizedBox(height: AppSpacing.md - 4),
          child,
        ],
      ),
    );
  }
}

/// A label above its value.
class InfoLine extends StatelessWidget {
  const InfoLine({super.key, required this.label, required this.value, this.ltr = false});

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

/// An icon, a label and its value on one row.
class FactRow extends StatelessWidget {
  const FactRow({super.key, required this.icon, required this.label, required this.value});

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

/// The administrator's note shown under an item, for example a rejection or suspension reason.
class NoteBox extends StatelessWidget {
  const NoteBox({super.key, required this.text, this.color = AppColors.navyLight});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: BorderDirectional(start: BorderSide(color: color, width: 3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm + 2),
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
      ),
    );
  }
}

Color decisionColor(ReviewDecision decision) => decision.isPositive ? AppColors.success : AppColors.error;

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

/// One document version: its status, file, automatic check results, and the view, download and decision
/// actions. A decision button is shown only when its callback is given.
class DocumentReviewCard extends StatelessWidget {
  const DocumentReviewCard({
    super.key,
    required this.document,
    required this.title,
    required this.busy,
    required this.enabled,
    required this.failure,
    required this.onView,
    required this.onDownload,
    this.onApprove,
    this.onReject,
    this.onRevoke,
  });

  final AdminDocument document;
  final String title;
  final bool busy;
  final bool enabled;
  final String? failure;
  final VoidCallback onView;
  final VoidCallback onDownload;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd(l10n.localeName);
    final (icon, color) = documentStatusStyle(document.status, hasFile: document.hasFile);
    final (summaryIcon, summaryColor) = _resultStyle(document.formatChecks);
    final reviewedAt = document.reviewedAt;
    final details = [
      if (document.hasFile && document.sizeBytes != null) formatFileSize(document.sizeBytes!, l10n),
      l10n.documentUploadedOn(dateFormat.format(document.uploadedAt.toLocal())),
    ];
    final metaStyle = textTheme.bodyMedium?.copyWith(color: AppColors.muted);
    const decisionSize = Size(0, 48);
    ButtonStyle outlined(Color color) => OutlinedButton.styleFrom(
          foregroundColor: color,
          minimumSize: decisionSize,
          side: BorderSide(color: enabled ? color : AppColors.outline),
        );
    final decisions = [
      if (onReject != null)
        OutlinedButton.icon(
          onPressed: enabled ? onReject : null,
          style: outlined(AppColors.error),
          icon: const Icon(Icons.block),
          label: Text(l10n.actionReject),
        ),
      if (onRevoke != null)
        OutlinedButton.icon(
          onPressed: enabled ? onRevoke : null,
          style: outlined(AppColors.error),
          icon: const Icon(Icons.remove_moderator_outlined),
          label: Text(l10n.actionRevoke),
        ),
      if (onApprove != null)
        FilledButton.icon(
          onPressed: enabled ? onApprove : null,
          style: FilledButton.styleFrom(backgroundColor: AppColors.success, minimumSize: decisionSize),
          icon: const Icon(Icons.task_alt),
          label: Text(l10n.actionApprove),
        ),
    ];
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
                        title,
                        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: [
                          StatusPill(
                            label: document.hasFile
                                ? adminDocumentStatus(document.status, l10n)
                                : l10n.documentNotUploaded,
                            icon: icon,
                            color: color,
                          ),
                          if (document.isRenewal && document.status == DocumentReviewStatus.pendingReview)
                            StatusPill(label: l10n.documentRenewal, icon: Icons.autorenew, color: AppColors.navyLight),
                        ],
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
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 22),
                child: Text(details.join(' · '), style: metaStyle),
              ),
            ],
            if (reviewedAt != null && document.reviewerName != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.reviewedByOn(document.reviewerName!, dateFormat.format(reviewedAt.toLocal())), style: metaStyle),
            ],
            if (document.reviewNote != null) ...[
              const SizedBox(height: AppSpacing.sm),
              NoteBox(text: l10n.documentReviewNote(document.reviewNote!)),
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
            if (decisions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              DecisionButtons(children: decisions),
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

/// Past decisions as a timeline, newest first as the server sends them. [describe] names what each decision
/// was about.
class ReviewHistory extends StatelessWidget {
  const ReviewHistory({super.key, required this.events, required this.describe});

  final List<ReviewEvent> events;
  final String Function(ReviewEvent event) describe;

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
                        switch (event.decision) {
                          ReviewDecision.approved || ReviewDecision.restored => Icons.task_alt,
                          ReviewDecision.suspended => Icons.pause_circle_outline,
                          _ => Icons.block,
                        },
                        size: 20,
                        color: decisionColor(event.decision),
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
                        Text(describe(event), style: textTheme.titleSmall?.copyWith(color: AppColors.ink)),
                        const SizedBox(height: 2),
                        Text(
                          '${event.decision.label(l10n)} · '
                          '${l10n.reviewedByOn(event.reviewerName, dateFormat.format(event.createdAt.toLocal()))}',
                          style: textTheme.bodyMedium?.copyWith(color: decisionColor(event.decision)),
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

/// Asks for the reason of a rejection, revocation or suspension. Mirrors the server rule: at least 5
/// characters, including letters.
class ReasonDialog extends StatefulWidget {
  const ReasonDialog({
    super.key,
    required this.title,
    required this.label,
    required this.confirmLabel,
    this.hint,
    this.maxLength = 1000,
  });

  final String title;
  final String label;
  final String confirmLabel;
  final String? hint;

  /// The longest reason the server accepts for this action.
  final int maxLength;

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
      // Scrolls on short screens, where a long title and the note field do not fit together.
      scrollable: true,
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
              Text(widget.hint ?? l10n.rejectionDialogHint, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _controller,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: widget.maxLength,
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
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Decision buttons side by side, or stacked when they would not fit their labels (narrow phones, nested panels).
class DecisionButtons extends StatelessWidget {
  const DecisionButtons({super.key, required this.children});

  final List<Widget> children;

  /// The width one button needs for its icon and a short label.
  static const _buttonWidth = 150.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= _buttonWidth * children.length) {
          return Row(
            children: [
              for (final (index, button) in children.indexed) ...[
                if (index > 0) const SizedBox(width: AppSpacing.sm + 4),
                Expanded(child: button),
              ],
            ],
          );
        }
        return Spaced(gap: AppSpacing.sm, children: children);
      },
    );
  }
}
