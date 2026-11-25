import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/admin_review.dart';
import '../models/owner_listing.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/centered_content.dart';
import '../widgets/count_tile.dart';
import '../widgets/icon_label.dart';
import '../widgets/language_button.dart';
import '../widgets/listing_status_badge.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';
import 'admin_listing_screen.dart';

/// The administrator's home: counts from `GET /admin/summary` and the review queue from `GET /admin/listings`.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  ListingStatus? _status = ListingStatus.pendingReview;
  DocumentFilter? _documents;
  late Future<AdminSummary> _summary = _loadSummary();
  late Future<List<QueueItem>> _queue = _loadQueue();

  Future<AdminSummary> _loadSummary() => widget.auth.authorized((api, idToken) => api.fetchAdminSummary(idToken));

  Future<List<QueueItem>> _loadQueue() => widget.auth.authorized(
        (api, idToken) => api.fetchReviewQueue(idToken, status: _status, documents: _documents),
      );

  void _reload() {
    setState(() {
      _summary = _loadSummary();
      _queue = _loadQueue();
    });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await Future.wait([_summary, _queue]);
    } on Object {
      // Errors are shown by the FutureBuilders.
    }
  }

  void _setStatus(ListingStatus? status) {
    setState(() {
      _status = status;
      _queue = _loadQueue();
    });
  }

  void _setDocuments(DocumentFilter? documents) {
    setState(() {
      _documents = documents;
      _queue = _loadQueue();
    });
  }

  Future<void> _open(QueueItem item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => AdminListingScreen(
          auth: widget.auth,
          listingId: item.id,
          onToggleLanguage: widget.onToggleLanguage,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.adminDashboardTitle, overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.administrator,
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            children: [
              _Header(profile: widget.auth.profile!),
              const SizedBox(height: AppSpacing.md),
              CenteredContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SummaryCounts(summary: _summary),
                    const SizedBox(height: AppSpacing.lg),
                    Text(l10n.reviewQueueTitle, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.sm),
                    _Filters(
                      status: _status,
                      documents: _documents,
                      onStatus: _setStatus,
                      onDocuments: _setDocuments,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FutureBuilder<List<QueueItem>>(
                      future: _queue,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return StatusMessage.loading(message: l10n.loadingQueue);
                        }
                        if (snapshot.hasError) {
                          return StatusMessage(
                            icon: Icons.cloud_off_outlined,
                            title: l10n.queueLoadFailed,
                            message: reviewFailureText(snapshot.error!, l10n),
                            actionLabel: l10n.retry,
                            onAction: _reload,
                          );
                        }
                        final items = snapshot.requireData;
                        if (items.isEmpty) {
                          return StatusMessage(
                            icon: Icons.inbox_outlined,
                            title: l10n.queueEmpty,
                            message: l10n.queueEmptyHint,
                          );
                        }
                        return _QueueList(items: items, onOpen: _open);
                      },
                    ),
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

class _Header extends StatelessWidget {
  const _Header({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.navy, AppColors.navyLight],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: CenteredContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.welcomeGreeting(profile.firstName),
                style: textTheme.headlineSmall?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.xs),
              IconLabel(
                icon: Icons.admin_panel_settings_outlined,
                text: l10n.adminRoleLine(profile.email),
                style: textTheme.titleSmall?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.reviewDisclaimer, style: textTheme.bodySmall?.copyWith(color: Colors.white70)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two counters per row on phones, all four in one row from tablet width.
class _SummaryCounts extends StatelessWidget {
  const _SummaryCounts({required this.summary});

  final Future<AdminSummary> summary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<AdminSummary>(
      future: summary,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator(minHeight: 2);
        }
        if (snapshot.hasError) {
          return Text(l10n.sectionLoadFailed, style: const TextStyle(color: AppColors.error));
        }
        final data = snapshot.requireData;
        final counters = [
          (l10n.adminCountPending, data.listingsPendingReview, ListingStatus.pendingReview),
          (l10n.adminCountApproved, data.listingsApproved, ListingStatus.approved),
          (l10n.adminCountRejected, data.listingsRejected, ListingStatus.rejected),
        ];
        return LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= Breakpoints.tablet ? 4 : 2;
            final width = ((constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns).floorToDouble();
            return Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final (label, count, status) in counters)
                  SizedBox(
                    width: width,
                    child: CountTile(
                      label: label,
                      count: count,
                      icon: ListingStatusBadge.styleOf(status).$1,
                      color: ListingStatusBadge.styleOf(status).$2,
                    ),
                  ),
                SizedBox(
                  width: width,
                  child: CountTile(
                    label: l10n.adminCountDocuments,
                    count: data.documentsPendingReview,
                    icon: Icons.description_outlined,
                    color: AppColors.ocean,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({required this.status, required this.documents, required this.onStatus, required this.onDocuments});

  final ListingStatus? status;
  final DocumentFilter? documents;
  final ValueChanged<ListingStatus?> onStatus;
  final ValueChanged<DocumentFilter?> onDocuments;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    Widget chips<T>(String title, List<(T?, String)> options, T? selected, ValueChanged<T?> onSelected) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.labelLarge),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final (value, label) in options)
                ChoiceChip(
                  label: Text(label),
                  selected: selected == value,
                  onSelected: (_) => onSelected(value),
                  labelStyle: TextStyle(color: selected == value ? Colors.white : AppColors.navy),
                ),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        chips<ListingStatus>(
          l10n.filterListingStatus,
          [(null, l10n.categoryAll), for (final value in reviewableStatuses) (value, value.label(l10n))],
          status,
          onStatus,
        ),
        const SizedBox(height: AppSpacing.sm),
        chips<DocumentFilter>(
          l10n.filterDocuments,
          [(null, l10n.categoryAll), for (final value in DocumentFilter.values) (value, value.label(l10n))],
          documents,
          onDocuments,
        ),
      ],
    );
  }
}

class _QueueList extends StatelessWidget {
  const _QueueList({required this.items, required this.onOpen});

  final List<QueueItem> items;
  final ValueChanged<QueueItem> onOpen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= Breakpoints.desktop ? 2 : 1;
        final width = ((constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns).floorToDouble();
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            for (final item in items)
              SizedBox(width: width, child: QueueCard(item: item, onTap: () => onOpen(item))),
          ],
        );
      },
    );
  }
}

class QueueCard extends StatelessWidget {
  const QueueCard({super.key, required this.item, required this.onTap});

  final QueueItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd(locale);
    final submitted = item.submittedAt;
    final reviewed = item.reviewedAt;
    final when = item.status == ListingStatus.pendingReview || reviewed == null
        ? (submitted == null ? null : l10n.submittedOn(dateFormat.format(submitted.toLocal())))
        : l10n.reviewedOn(dateFormat.format(reviewed.toLocal()));
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ListingStatusBadge(status: item.status),
                  Text(item.category.label(l10n), style: textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                localized(item.title, item.titleEn, locale),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: AppSpacing.xs),
              IconLabel(
                icon: Icons.storefront_outlined,
                text: '${localized(item.businessName, item.businessNameEn, locale)} · ${item.ownerName}',
              ),
              const SizedBox(height: AppSpacing.xs),
              IconLabel(icon: Icons.place_outlined, text: localized(item.marinaName, item.marinaNameEn, locale)),
              if (when != null) ...[
                const SizedBox(height: AppSpacing.xs),
                IconLabel(icon: Icons.event_outlined, text: when),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.queueDocumentCounts(
                  item.documentsApproved,
                  item.documentsPending,
                  item.documentsRejected,
                  item.documentsMissing,
                ),
                style: textTheme.bodySmall?.copyWith(
                  color: item.documentsRejected + item.documentsMissing > 0 ? AppColors.error : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
