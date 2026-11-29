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
import '../widgets/admin_shell.dart';
import '../widgets/admin_ui.dart';
import '../widgets/icon_label.dart';
import '../widgets/listing_status_badge.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_donut.dart';
import '../widgets/status_message.dart';
import 'account_screen.dart';
import 'admin_listing_screen.dart';

/// The request "Start review" opens: the one waiting longest, as the server orders the queue.
/// Requests without a submission date (not expected for pending ones) come last.
QueueItem? oldestPending(List<QueueItem> items) {
  final pending = [for (final item in items) if (item.status == ListingStatus.pendingReview) item];
  if (pending.isEmpty) {
    return null;
  }
  pending.sort((a, b) {
    final aDate = a.submittedAt;
    final bDate = b.submittedAt;
    if (aDate == null || bDate == null) {
      return aDate == bDate ? a.id.compareTo(b.id) : (aDate == null ? 1 : -1);
    }
    final byDate = aDate.compareTo(bDate);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  });
  return pending.first;
}

/// The administrator's home: a welcome with the next request to review, the listing status chart and
/// counts from `GET /admin/summary`, and the filterable review queue from `GET /admin/listings`.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  static const _defaultStatus = ListingStatus.pendingReview;

  ListingStatus? _status = _defaultStatus;
  DocumentFilter? _documents;
  late Future<AdminSummary> _summary = _loadSummary();
  late Future<List<QueueItem>> _queue = _loadQueue();

  /// Every waiting request, independent of the filters, for "Start review". While the queue shows exactly
  /// the waiting requests, it is the same request.
  late Future<List<QueueItem>> _pending = _queue;

  bool get _showsAllPending => _status == ListingStatus.pendingReview && _documents == null;

  Future<AdminSummary> _loadSummary() => widget.auth.authorized((api, idToken) => api.fetchAdminSummary(idToken));

  Future<List<QueueItem>> _loadQueue() => widget.auth.authorized(
        (api, idToken) => api.fetchReviewQueue(idToken, status: _status, documents: _documents),
      );

  Future<List<QueueItem>> _loadPending() => widget.auth.authorized(
        (api, idToken) => api.fetchReviewQueue(idToken, status: ListingStatus.pendingReview),
      );

  void _reload() {
    setState(() {
      _summary = _loadSummary();
      _queue = _loadQueue();
      _pending = _showsAllPending ? _queue : _loadPending();
    });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await Future.wait([_summary, _queue, _pending]);
    } on Object {
      // Errors are shown by the FutureBuilders.
    }
  }

  void _setFilters(ListingStatus? status, DocumentFilter? documents) {
    if (status == _status && documents == _documents) {
      return;
    }
    setState(() {
      _status = status;
      _documents = documents;
      _queue = _loadQueue();
    });
  }

  /// The chart and its legend select a status; selecting the shown status again shows every status.
  void _toggleStatus(ListingStatus status) => _setFilters(_status == status ? null : status, _documents);

  void _toggleDocuments(DocumentFilter documents) => _documents == documents
      ? _setFilters(_status, null)
      : _setFilters(ListingStatus.pendingReview, documents);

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
    // The request may have been decided, withdrawn or changed meanwhile.
    if (mounted) {
      _reload();
    }
  }

  void _browseTrips() => Navigator.of(context).popUntil((route) => route.isFirst);

  void _openAccount() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => AccountScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminShell(
      title: l10n.adminDashboardTitle,
      onToggleLanguage: widget.onToggleLanguage,
      onBrowseTrips: _browseTrips,
      onOpenAccount: _openAccount,
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.administrator,
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            children: [
              AdminContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _WelcomeHero(
                      name: widget.auth.profile!.firstName,
                      summary: _summary,
                      pending: _pending,
                      onOpen: _open,
                      onRetry: _reload,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _Overview(
                      summary: _summary,
                      status: _status,
                      documents: _documents,
                      onRetry: _reload,
                      onStatus: _toggleStatus,
                      onDocuments: _toggleDocuments,
                      onShowAll: () => _setFilters(null, _documents),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    _QueueSection(
                      queue: _queue,
                      status: _status,
                      documents: _documents,
                      onFilters: _setFilters,
                      onRetry: _reload,
                      onOpen: _open,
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

/// The greeting and the next action: how many requests wait, which one is next, and a button that opens it.
class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({
    required this.name,
    required this.summary,
    required this.pending,
    required this.onOpen,
    required this.onRetry,
  });

  final String name;
  final Future<AdminSummary> summary;
  final Future<List<QueueItem>> pending;
  final ValueChanged<QueueItem> onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      child: _panel(l10n, textTheme),
    );
  }

  Widget _panel(AppLocalizations l10n, TextTheme textTheme) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg + 4),
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [AppColors.navy, Color(0xFF0F3550)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          final greeting = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.adminWelcome(name),
                style: (wide ? textTheme.headlineMedium : textTheme.headlineSmall)
                    ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.adminSubtitleDefault,
                style: textTheme.titleMedium?.copyWith(color: Colors.white.withValues(alpha: 0.82)),
              ),
            ],
          );
          final next = _NextReview(summary: summary, pending: pending, onOpen: onOpen, onRetry: onRetry);
          return Padding(
            padding: EdgeInsets.all(wide ? AppSpacing.lg + 4 : AppSpacing.md + 4),
            child: wide
                ? Row(
                    children: [
                      Expanded(child: greeting),
                      const SizedBox(width: AppSpacing.lg),
                      SizedBox(width: 400, child: next),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [greeting, const SizedBox(height: AppSpacing.md + 4), next],
                  ),
          );
        },
      ),
    );
  }
}

class _NextReview extends StatelessWidget {
  const _NextReview({required this.summary, required this.pending, required this.onOpen, required this.onRetry});

  final Future<AdminSummary> summary;
  final Future<List<QueueItem>> pending;
  final ValueChanged<QueueItem> onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final onDark = textTheme.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.85));
    final buttonStyle = FilledButton.styleFrom(
      backgroundColor: AppColors.cyan,
      foregroundColor: AppColors.navy,
      disabledBackgroundColor: Colors.white.withValues(alpha: 0.18),
      disabledForegroundColor: Colors.white70,
      minimumSize: const Size.fromHeight(50),
      textStyle: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md + 2),
        child: FutureBuilder<List<QueueItem>>(
          future: pending,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.priorityTitle, style: onDark),
                  const SizedBox(height: AppSpacing.md - 4),
                  FilledButton.icon(
                    onPressed: null,
                    style: buttonStyle,
                    icon: const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70),
                    ),
                    label: Text(l10n.loadingQueue),
                  ),
                ],
              );
            }
            if (snapshot.hasError) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IconLabel(icon: Icons.cloud_off_outlined, text: l10n.pendingLoadFailed, style: onDark),
                  const SizedBox(height: AppSpacing.md - 4),
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.refresh),
                    label: Text(l10n.retry),
                  ),
                ],
              );
            }
            final next = oldestPending(snapshot.requireData);
            if (next == null) {
              return Row(
                children: [
                  const Icon(Icons.task_alt, color: AppColors.mint, size: 32),
                  const SizedBox(width: AppSpacing.md - 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.heroAllClear,
                          style: textTheme.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }
            return FutureBuilder<AdminSummary>(
              future: summary,
              builder: (context, summarySnapshot) {
                // The summary count is authoritative; the queue list is capped by the server.
                final count = summarySnapshot.hasData
                    ? summarySnapshot.requireData.listingsPendingReview
                    : snapshot.requireData.where((item) => item.status == ListingStatus.pendingReview).length;
                final submitted = next.submittedAt;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      label: '${l10n.adminCountPending}: $count',
                      excludeSemantics: true,
                      child: Row(
                        children: [
                          Text(
                            '$count',
                            style: textTheme.displaySmall
                                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1),
                          ),
                          const SizedBox(width: AppSpacing.md - 4),
                          Expanded(
                            child: Text(
                              l10n.adminCountPending,
                              style: textTheme.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md - 4),
                    Text(
                      l10n.nextRequest(localized(next.title, next.titleEn, l10n.localeName)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: onDark?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (submitted != null)
                      Text(
                        l10n.submittedOn(DateFormat.yMMMd(l10n.localeName).format(submitted.toLocal())),
                        style: textTheme.bodyMedium?.copyWith(color: Colors.white70),
                      ),
                    const SizedBox(height: AppSpacing.md - 2),
                    FilledButton.icon(
                      onPressed: () => onOpen(next),
                      style: buttonStyle,
                      icon: const Icon(Icons.rate_review_outlined),
                      label: Text(l10n.startReviewing),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// The status chart with its legend, and the other counts. Every interactive part filters the queue and
/// shows the filter it stands for as selected.
class _Overview extends StatelessWidget {
  const _Overview({
    required this.summary,
    required this.status,
    required this.documents,
    required this.onRetry,
    required this.onStatus,
    required this.onDocuments,
    required this.onShowAll,
  });

  final Future<AdminSummary> summary;
  final ListingStatus? status;
  final DocumentFilter? documents;
  final VoidCallback onRetry;
  final ValueChanged<ListingStatus> onStatus;
  final ValueChanged<DocumentFilter> onDocuments;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<AdminSummary>(
      future: summary,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done && snapshot.hasError) {
          return AdminSurface(
            child: Row(
              children: [
                const Icon(Icons.cloud_off_outlined, color: AppColors.error),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(l10n.summaryLoadFailed, style: Theme.of(context).textTheme.bodyLarge)),
                TextButton(onPressed: onRetry, child: Text(l10n.retry)),
              ],
            ),
          );
        }
        final data = snapshot.connectionState == ConnectionState.done ? snapshot.data : null;
        final List<Widget>? metrics = data == null
            ? null
            : [
                MetricCard(
                  label: l10n.adminCountDocuments,
                  caption: l10n.metricDocumentsHint,
                  count: data.documentsPendingReview,
                  icon: Icons.description_outlined,
                  color: AppColors.teal,
                  selected: documents == DocumentFilter.awaitingReview,
                  onTap: () => onDocuments(DocumentFilter.awaitingReview),
                  compact: true,
                ),
                MetricCard(
                  label: l10n.adminBoatOwners,
                  caption: l10n.metricOwnersHint,
                  count: data.usersByRole['boat_owner'] ?? 0,
                  icon: Icons.directions_boat_outlined,
                  color: AppColors.navyLight,
                  compact: true,
                ),
                MetricCard(
                  label: l10n.adminCustomers,
                  caption: l10n.metricCustomersHint,
                  count: data.usersByRole['customer'] ?? 0,
                  icon: Icons.groups_outlined,
                  color: AppColors.ocean,
                  compact: true,
                ),
              ];
        final chart = AdminSurface(
          child: data == null
              ? const _ChartSkeleton()
              : _StatusChart(summary: data, selected: status, onSelect: onStatus, onShowAll: onShowAll),
        );
        return LayoutBuilder(
          builder: (context, constraints) {
            final side =
                metrics ?? [for (var index = 0; index < 3; index++) const AdminSurface(child: _MetricSkeleton())];
            if (constraints.maxWidth >= 860) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: chart),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(flex: 2, child: _Stack(children: side)),
                ],
              );
            }
            if (constraints.maxWidth >= 600) {
              final width = ((constraints.maxWidth - AppSpacing.md) / 2).floorToDouble();
              return _Stack(
                children: [
                  chart,
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md - 4,
                    children: [for (final card in side) SizedBox(width: width, child: card)],
                  ),
                ],
              );
            }
            return _Stack(children: [chart, ...side]);
          },
        );
      },
    );
  }
}

class _Stack extends StatelessWidget {
  const _Stack({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.md - 4),
          child,
        ],
      ],
    );
  }
}

class _StatusChart extends StatelessWidget {
  const _StatusChart({required this.summary, required this.selected, required this.onSelect, required this.onShowAll});

  final AdminSummary summary;
  final ListingStatus? selected;
  final ValueChanged<ListingStatus> onSelect;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final segments = [
      for (final (status, value) in [
        (ListingStatus.pendingReview, summary.listingsPendingReview),
        (ListingStatus.approved, summary.listingsApproved),
        (ListingStatus.rejected, summary.listingsRejected),
      ])
        DonutSegment(
          id: status,
          label: status.label(l10n),
          value: value,
          color: switch (status) {
            ListingStatus.pendingReview => AppColors.gold,
            ListingStatus.approved => AppColors.teal,
            _ => AppColors.error,
          },
        ),
    ];
    final total = segments.fold(0, (sum, segment) => sum + segment.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l10n.chartTitle,
          subtitle: l10n.chartHint,
          trailing: selected == null
              ? null
              : TextButton.icon(
                  onPressed: onShowAll,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
                  icon: const Icon(Icons.restart_alt),
                  label: Text(l10n.chartShowAll),
                ),
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final row = constraints.maxWidth >= 460;
            final donut = StatusDonut<ListingStatus>(
              segments: segments,
              selected: selected,
              onSelect: onSelect,
              size: row ? 200 : 176,
              totalLabel: l10n.chartTotal,
              percentLabel: l10n.chartPercent,
              semanticLabel: l10n.chartSemantics(
                summary.listingsPendingReview,
                summary.listingsApproved,
                summary.listingsRejected,
                total,
              ),
            );
            final legend = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (total == 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      l10n.chartEmpty,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.muted),
                    ),
                  ),
                for (final segment in segments)
                  _LegendItem(
                    segment: segment,
                    total: total,
                    selected: segment.id == selected,
                    onTap: () => onSelect(segment.id),
                  ),
              ],
            );
            return row
                ? Row(
                    children: [donut, const SizedBox(width: AppSpacing.lg), Expanded(child: legend)],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [Center(child: donut), const SizedBox(height: AppSpacing.md), legend],
                  );
          },
        ),
      ],
    );
  }
}

/// A chart status as a button: colour key, name, count and share. Selected when the queue shows that status.
class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.segment, required this.total, required this.selected, required this.onTap});

  final DonutSegment<ListingStatus> segment;
  final int total;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final percent = l10n.chartPercent(percentOf(segment.value, total));
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs + 2),
      child: Semantics(
        container: true,
        button: true,
        selected: selected,
        label: '${segment.label}: ${segment.value}, $percent',
        excludeSemantics: true,
        child: Material(
          color: selected ? segment.color.withValues(alpha: 0.1) : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: selected ? segment.color : AppColors.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md - 4, vertical: AppSpacing.sm),
                child: Row(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(color: segment.color, borderRadius: BorderRadius.circular(4)),
                      child: const SizedBox.square(dimension: 14),
                    ),
                    const SizedBox(width: AppSpacing.md - 4),
                    Expanded(
                      child: Text(
                        segment.label,
                        style: textTheme.titleSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      '${segment.value}',
                      style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    SizedBox(
                      width: 48,
                      child: Text(
                        percent,
                        textAlign: TextAlign.end,
                        style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Icon(Icons.check_circle, size: 18, color: segment.color),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChartSkeleton extends StatelessWidget {
  const _ChartSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonBox(width: 180, height: 20),
        SizedBox(height: AppSpacing.md),
        Center(child: SkeletonBox(width: 160, height: 160)),
      ],
    );
  }
}

class _MetricSkeleton extends StatelessWidget {
  const _MetricSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        SkeletonBox(width: 44, height: 44),
        SizedBox(width: AppSpacing.md),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [SkeletonBox(width: 48, height: 24), SizedBox(height: AppSpacing.sm), SkeletonBox(width: 120, height: 14)],
        ),
      ],
    );
  }
}

class _QueueSection extends StatelessWidget {
  const _QueueSection({
    required this.queue,
    required this.status,
    required this.documents,
    required this.onFilters,
    required this.onRetry,
    required this.onOpen,
  });

  final Future<List<QueueItem>> queue;
  final ListingStatus? status;
  final DocumentFilter? documents;
  final void Function(ListingStatus? status, DocumentFilter? documents) onFilters;
  final VoidCallback onRetry;
  final ValueChanged<QueueItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<QueueItem>>(
      future: queue,
      builder: (context, snapshot) {
        final done = snapshot.connectionState == ConnectionState.done;
        final items = done && !snapshot.hasError ? snapshot.data : null;
        final Widget content;
        if (!done) {
          content = StatusMessage.loading(message: l10n.loadingQueue);
        } else if (snapshot.hasError) {
          content = StatusMessage(
            icon: Icons.cloud_off_outlined,
            title: l10n.queueLoadFailed,
            message: reviewFailureText(snapshot.error!, l10n),
            actionLabel: l10n.retry,
            onAction: onRetry,
          );
        } else if (items!.isEmpty) {
          final caughtUp = status == ListingStatus.pendingReview && documents == null;
          content = AdminSurface(
            child: StatusMessage(
              icon: caughtUp ? Icons.task_alt : Icons.filter_alt_off_outlined,
              title: caughtUp ? l10n.queueAllCaughtUp : l10n.queueEmpty,
              message: caughtUp ? l10n.queueAllCaughtUpHint : l10n.queueEmptyHint,
              actionLabel: caughtUp ? null : l10n.clearFilters,
              onAction: caughtUp ? null : () => onFilters(null, null),
            ),
          );
        } else {
          content = _QueueGrid(items: items, onOpen: onOpen);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: l10n.reviewQueueTitle,
              trailing: items == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: StatusPill(
                        label: l10n.queueResultCount(items.length),
                        icon: Icons.layers_outlined,
                        color: AppColors.navyLight,
                      ),
                    ),
            ),
            const SizedBox(height: AppSpacing.md),
            _Filters(
              status: status,
              documents: documents,
              onStatus: (value) => onFilters(value, documents),
              onDocuments: (value) => onFilters(status, value),
              onClear: () => onFilters(null, null),
            ),
            const SizedBox(height: AppSpacing.lg),
            content,
          ],
        );
      },
    );
  }
}

/// The two filter groups, side by side with a divider on wide screens and stacked on phones, with a
/// reset button while any filter is applied.
class _Filters extends StatelessWidget {
  const _Filters({
    required this.status,
    required this.documents,
    required this.onStatus,
    required this.onDocuments,
    required this.onClear,
  });

  final ListingStatus? status;
  final DocumentFilter? documents;
  final ValueChanged<ListingStatus?> onStatus;
  final ValueChanged<DocumentFilter?> onDocuments;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    Widget group<T>(String title, IconData icon, List<(T?, String)> options, T? selected, ValueChanged<T?> onSelected) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          IconLabel(
            icon: icon,
            text: title,
            style: textTheme.titleSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final (value, label) in options)
                FilterPill(label: label, selected: selected == value, onSelected: () => onSelected(value)),
            ],
          ),
        ],
      );
    }

    final statusGroup = group<ListingStatus>(
      l10n.filterListingStatus,
      Icons.flag_outlined,
      [(null, l10n.categoryAll), for (final value in reviewableStatuses) (value, value.label(l10n))],
      status,
      onStatus,
    );
    final documentsGroup = group<DocumentFilter>(
      l10n.filterDocuments,
      Icons.folder_open_outlined,
      [(null, l10n.categoryAll), for (final value in DocumentFilter.values) (value, value.label(l10n))],
      documents,
      onDocuments,
    );
    final filtered = status != null || documents != null;
    return AdminSurface(
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Wraps so the reset button moves under the title on narrow phones.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.tune, color: AppColors.teal),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        l10n.filtersTitle,
                        style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              if (filtered)
                TextButton.icon(
                  onPressed: onClear,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
                  icon: const Icon(Icons.filter_alt_off_outlined),
                  label: Text(l10n.clearFilters),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md - 4),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 760) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: statusGroup),
                    Container(
                      width: 1,
                      height: 96,
                      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      color: AppColors.outline,
                    ),
                    Expanded(child: documentsGroup),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [statusGroup, const Divider(height: AppSpacing.xl), documentsGroup],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Two equal-height cards per row only when there are several requests and enough width; a single request
/// gets a full-width card laid out horizontally on wide screens instead of a narrow card beside empty space.
class _QueueGrid extends StatelessWidget {
  const _QueueGrid({required this.items, required this.onOpen});

  final List<QueueItem> items;
  final ValueChanged<QueueItem> onOpen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = items.length > 1 && constraints.maxWidth >= 820 ? 2 : 1;
        final horizontal = columns == 1 && constraints.maxWidth >= 700;
        final rows = <Widget>[];
        for (var start = 0; start < items.length; start += columns) {
          final row = items.skip(start).take(columns).toList();
          rows.add(
            columns == 1
                ? QueueCard(item: row.single, onTap: () => onOpen(row.single), horizontal: horizontal)
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var index = 0; index < columns; index++) ...[
                          if (index > 0) const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: index < row.length
                                ? QueueCard(item: row[index], onTap: () => onOpen(row[index]), fillHeight: true)
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ),
          );
        }
        return _Stack(children: rows);
      },
    );
  }
}

/// A request in the queue: what it is, who runs it, where, when, how far its documents are, and a clear
/// action to open it.
class QueueCard extends StatefulWidget {
  const QueueCard({
    super.key,
    required this.item,
    required this.onTap,
    this.fillHeight = false,
    this.horizontal = false,
  });

  final QueueItem item;
  final VoidCallback onTap;

  /// Pushes the action button to the bottom when the card is stretched to match its neighbour.
  final bool fillHeight;

  /// Details on the start side, documents and action on the end side, for a lone card on a wide screen.
  final bool horizontal;

  @override
  State<QueueCard> createState() => _QueueCardState();
}

class _QueueCardState extends State<QueueCard> {
  bool _highlighted = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd(locale);
    final submitted = item.submittedAt;
    final reviewed = item.reviewedAt;
    final pending = item.status == ListingStatus.pendingReview;
    final when = pending || reviewed == null
        ? (submitted == null ? null : l10n.submittedOn(dateFormat.format(submitted.toLocal())))
        : l10n.reviewedOn(dateFormat.format(reviewed.toLocal()));
    final metaStyle = textTheme.bodyLarge?.copyWith(color: AppColors.muted, fontSize: 15);
    final buttonText = textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    final action = pending
        ? FilledButton.icon(
            onPressed: widget.onTap,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.teal,
              minimumSize: const Size.fromHeight(50),
              textStyle: buttonText,
            ),
            icon: const Icon(Icons.rate_review_outlined),
            label: Text(l10n.reviewRequest),
          )
        : OutlinedButton.icon(
            onPressed: widget.onTap,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.navy,
              minimumSize: const Size.fromHeight(50),
              textStyle: buttonText,
            ),
            icon: const Icon(Icons.visibility_outlined),
            label: Text(l10n.viewRequest),
          );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(child: ListingStatusBadge(status: item.status)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                item.category.label(l10n),
                textAlign: widget.horizontal ? TextAlign.start : TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall?.copyWith(color: AppColors.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md - 4),
        Text(
          localized(item.title, item.titleEn, locale),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: (widget.horizontal ? textTheme.headlineSmall : textTheme.titleLarge)
              ?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink, height: 1.3),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        IconLabel(
          icon: Icons.storefront_outlined,
          text: localized(item.businessName, item.businessNameEn, locale),
          style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        IconLabel(icon: Icons.person_outline, text: item.ownerName, style: metaStyle),
        const SizedBox(height: 6),
        IconLabel(icon: Icons.place_outlined, text: localized(item.marinaName, item.marinaNameEn, locale), style: metaStyle),
        if (when != null) ...[
          const SizedBox(height: 6),
          IconLabel(icon: Icons.event_outlined, text: when, style: metaStyle),
        ],
      ],
    );
    final Widget body;
    if (widget.horizontal) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: details),
          const SizedBox(width: AppSpacing.lg),
          SizedBox(
            width: 340,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_DocumentProgress(item: item), const SizedBox(height: AppSpacing.md), action],
            ),
          ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          details,
          const SizedBox(height: AppSpacing.md),
          _DocumentProgress(item: item),
          if (widget.fillHeight) const Spacer() else const SizedBox(height: AppSpacing.md),
          if (widget.fillHeight) const SizedBox(height: AppSpacing.md),
          action,
        ],
      );
    }
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: _highlighted ? AppColors.teal : AppColors.outline, width: _highlighted ? 1.5 : 1),
      ),
      elevation: _highlighted ? 3 : 0,
      shadowColor: const Color(0x330A1628),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        onHover: (value) => setState(() => _highlighted = value),
        onFocusChange: (value) => setState(() => _highlighted = value),
        child: Padding(padding: const EdgeInsets.all(AppSpacing.md + 4), child: body),
      ),
    );
  }
}

/// How many of the request's documents are approved, and which ones still need something.
class _DocumentProgress extends StatelessWidget {
  const _DocumentProgress({required this.item});

  final QueueItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final total = item.documentsApproved + item.documentsPending + item.documentsRejected + item.documentsMissing;
    final complete = total > 0 && item.documentsApproved == total;
    final flags = [
      if (item.documentsPending > 0)
        (l10n.queueDocsPending(item.documentsPending), Icons.hourglass_top, AppColors.gold),
      if (item.documentsRejected > 0)
        (l10n.queueDocsRejected(item.documentsRejected), Icons.block, AppColors.error),
      if (item.documentsMissing > 0)
        (l10n.queueDocsMissing(item.documentsMissing), Icons.report_gmailerrorred_outlined, AppColors.error),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md - 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  complete ? Icons.task_alt : Icons.description_outlined,
                  size: 20,
                  color: complete ? AppColors.success : AppColors.navyLight,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.queueDocsApproved(item.documentsApproved, total),
                    style: textTheme.titleSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ProgressTrack(value: total == 0 ? 0 : item.documentsApproved / total),
            if (flags.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm + 2),
              Wrap(
                spacing: AppSpacing.md - 4,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final (label, icon, color) in flags)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 18, color: color),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            label,
                            style: textTheme.bodyLarge?.copyWith(color: color, fontWeight: FontWeight.w600, fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
