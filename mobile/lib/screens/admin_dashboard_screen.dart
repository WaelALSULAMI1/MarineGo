import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/admin_review.dart';
import '../models/owner_listing.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../models/verification.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_ui.dart';
import '../widgets/icon_label.dart';
import '../widgets/listing_status_badge.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';
import 'account_screen.dart';
import 'admin_listing_screen.dart';
import 'admin_owner_screen.dart';

/// The parts of the administrator dashboard.
enum AdminSection {
  overview(Icons.space_dashboard_outlined),
  requests(Icons.rate_review_outlined),
  owners(Icons.storefront_outlined),
  boats(Icons.directions_boat_outlined),
  trips(Icons.sailing_outlined);

  const AdminSection(this.icon);

  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
        AdminSection.overview => l10n.adminSectionOverview,
        AdminSection.requests => l10n.adminSectionRequests,
        AdminSection.owners => l10n.adminSectionOwners,
        AdminSection.boats => l10n.adminSectionBoats,
        AdminSection.trips => l10n.adminSectionTrips,
      };
}

/// The administrator's home: a welcome with the next verification request, the counts from
/// `GET /admin/summary`, and the verification requests, boat owners, registered boats and trips.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  AdminSection _section = AdminSection.overview;

  // Loaded when first shown, so nothing is requested while the role gate hides the dashboard.
  late Future<AdminSummary> _summary = _fetchSummary();
  late Future<List<VerificationRequest>> _requests = _fetchRequests();
  Future<List<OwnerOverview>>? _owners;
  Future<List<AdminBoat>>? _boats;
  Future<List<ModerationItem>>? _trips;

  Future<AdminSummary> _fetchSummary() => widget.auth.authorized((api, idToken) => api.fetchAdminSummary(idToken));

  Future<List<VerificationRequest>> _fetchRequests() =>
      widget.auth.authorized((api, idToken) => api.fetchVerificationRequests(idToken));

  void _reload() {
    setState(() {
      _summary = _fetchSummary();
      _requests = _fetchRequests();
      _owners = _boats = _trips = null;
    });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await Future.wait<Object>([_summary, _requests, ...[_owners, _boats, _trips].nonNulls]);
    } on Object {
      // Errors are shown by the FutureBuilders.
    }
  }

  void _show(AdminSection section) => setState(() => _section = section);

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (context) => screen));
    // Decisions taken there change the counts and lists.
    if (mounted) {
      _reload();
    }
  }

  void _openOwner(int ownerId) =>
      _push(AdminOwnerScreen(auth: widget.auth, ownerId: ownerId, onToggleLanguage: widget.onToggleLanguage));

  void _openListing(int listingId) =>
      _push(AdminListingScreen(auth: widget.auth, listingId: listingId, onToggleLanguage: widget.onToggleLanguage));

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
                      requests: _requests,
                      onOpen: (request) => _openOwner(request.ownerId),
                      onRetry: _reload,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final section in AdminSection.values)
                          FilterPill(
                            label: section.label(l10n),
                            icon: section.icon,
                            selected: _section == section,
                            onSelected: () => _show(section),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _sectionBody(l10n),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionBody(AppLocalizations l10n) {
    return switch (_section) {
      AdminSection.overview => _Overview(summary: _summary, onRetry: _reload, onShow: _show),
      AdminSection.requests => _FilteredList<VerificationRequest, void>(
          items: _requests,
          onRetry: _reload,
          emptyTitle: l10n.requestsEmpty,
          emptyMessage: l10n.requestsEmptyHint,
          itemBuilder: (request) => _RequestCard(request: request, onTap: () => _openOwner(request.ownerId)),
        ),
      AdminSection.owners => _FilteredList<OwnerOverview, OwnerStatus>(
          items: _owners ??= widget.auth.authorized((api, idToken) => api.fetchOwners(idToken)),
          onRetry: _reload,
          emptyTitle: l10n.ownersEmpty,
          filters: [for (final status in OwnerStatus.values) (status, status.label(l10n))],
          statusOf: (owner) => owner.status,
          itemBuilder: (owner) => _OwnerCard(owner: owner, onTap: () => _openOwner(owner.id)),
        ),
      AdminSection.boats => _FilteredList<AdminBoat, BoatStatus>(
          items: _boats ??= widget.auth.authorized((api, idToken) => api.fetchAdminBoats(idToken)),
          onRetry: _reload,
          emptyTitle: l10n.boatsEmpty,
          filters: [
            for (final status in BoatStatus.values)
              if (status != BoatStatus.archived) (status, status.label(l10n)),
          ],
          statusOf: (boat) => boat.status,
          itemBuilder: (boat) => _BoatCard(boat: boat, onTap: () => _openOwner(boat.ownerId)),
        ),
      AdminSection.trips => _FilteredList<ModerationItem, ListingStatus>(
          items: _trips ??= widget.auth.authorized((api, idToken) => api.fetchModerationListings(idToken)),
          onRetry: _reload,
          emptyTitle: l10n.tripsEmpty,
          filters: [for (final status in ListingStatus.values) (status, status.label(l10n))],
          statusOf: (item) => item.status,
          itemBuilder: (item) => _TripCard(item: item, onTap: () => _openListing(item.id)),
        ),
    };
  }
}

/// The greeting and the next action: how many requests wait, which one is next, and a button that opens it.
class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({
    required this.name,
    required this.summary,
    required this.requests,
    required this.onOpen,
    required this.onRetry,
  });

  final String name;
  final Future<AdminSummary> summary;
  final Future<List<VerificationRequest>> requests;
  final ValueChanged<VerificationRequest> onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      child: DecoratedBox(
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
            final next = _NextRequest(summary: summary, requests: requests, onOpen: onOpen, onRetry: onRetry);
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
      ),
    );
  }
}

class _NextRequest extends StatelessWidget {
  const _NextRequest({required this.summary, required this.requests, required this.onOpen, required this.onRetry});

  final Future<AdminSummary> summary;
  final Future<List<VerificationRequest>> requests;
  final ValueChanged<VerificationRequest> onOpen;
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
        child: FutureBuilder<List<VerificationRequest>>(
          future: requests,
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
            // The server lists the oldest request first.
            final next = snapshot.requireData.firstOrNull;
            if (next == null) {
              return Row(
                children: [
                  const Icon(Icons.task_alt, color: AppColors.mint, size: 32),
                  const SizedBox(width: AppSpacing.md - 4),
                  Expanded(
                    child: Text(
                      l10n.heroAllClear,
                      style: textTheme.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              );
            }
            return FutureBuilder<AdminSummary>(
              future: summary,
              builder: (context, summarySnapshot) {
                final count = summarySnapshot.data?.verificationRequests ?? snapshot.requireData.length;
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
                      l10n.nextRequest('${next.kind.label(l10n)} · ${next.businessName}'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: onDark?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      l10n.submittedOn(DateFormat.yMMMd(l10n.localeName).format(next.submittedAt.toLocal())),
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

/// The counts, each opening the section it is about.
class _Overview extends StatelessWidget {
  const _Overview({required this.summary, required this.onRetry, required this.onShow});

  final Future<AdminSummary> summary;
  final VoidCallback onRetry;
  final ValueChanged<AdminSection> onShow;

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
        final cards = data == null
            ? [for (var index = 0; index < 8; index++) const AdminSurface(child: _MetricSkeleton())]
            : [
                for (final (label, count, icon, color, section) in [
                  (l10n.adminCountPending, data.verificationRequests, Icons.rate_review_outlined, AppColors.gold,
                      AdminSection.requests),
                  (l10n.metricVerifiedOwners, data.verifiedOwners, Icons.verified_outlined, AppColors.success,
                      AdminSection.owners),
                  (l10n.metricSuspendedOwners, data.suspendedOwners, Icons.pause_circle_outline, AppColors.error,
                      AdminSection.owners),
                  (l10n.metricRegisteredBoats, data.registeredBoats, Icons.directions_boat_outlined, AppColors.navyLight,
                      AdminSection.boats),
                  (l10n.metricBoatsAwaiting, data.boatsAwaitingApproval, Icons.hourglass_top, AppColors.gold,
                      AdminSection.boats),
                  (l10n.metricPublishedTrips, data.publishedListings, Icons.public, AppColors.teal, AdminSection.trips),
                  (l10n.metricSuspendedTrips, data.suspendedListings, Icons.pause_circle_outline, AppColors.error,
                      AdminSection.trips),
                  (l10n.adminCustomers, data.usersByRole['customer'] ?? 0, Icons.groups_outlined, AppColors.ocean, null),
                ])
                  MetricCard(
                    label: label,
                    count: count,
                    icon: icon,
                    color: color,
                    compact: true,
                    onTap: section == null ? null : () => onShow(section),
                  ),
              ];
        return LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 860 ? 4 : (constraints.maxWidth >= 560 ? 2 : 1);
            final width = ((constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns).floorToDouble();
            return Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md - 4,
              children: [for (final card in cards) SizedBox(width: width, child: card)],
            );
          },
        );
      },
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

/// A loaded list with optional status filters, its loading, error and empty states.
class _FilteredList<T, S> extends StatefulWidget {
  const _FilteredList({
    super.key,
    required this.items,
    required this.onRetry,
    required this.emptyTitle,
    required this.itemBuilder,
    this.emptyMessage,
    this.filters = const [],
    this.statusOf,
  });

  final Future<List<T>> items;
  final VoidCallback onRetry;
  final String emptyTitle;
  final String? emptyMessage;
  final List<(S, String)> filters;
  final S Function(T item)? statusOf;
  final Widget Function(T item) itemBuilder;

  @override
  State<_FilteredList<T, S>> createState() => _FilteredListState<T, S>();
}

class _FilteredListState<T, S> extends State<_FilteredList<T, S>> {
  S? _status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<T>>(
      future: widget.items,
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
            onAction: widget.onRetry,
          );
        }
        final status = _status;
        final items = [
          for (final item in snapshot.requireData)
            if (status == null || widget.statusOf!(item) == status) item,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.filters.isNotEmpty) ...[
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilterPill(label: l10n.categoryAll, selected: status == null, onSelected: () => setState(() => _status = null)),
                  for (final (value, label) in widget.filters)
                    FilterPill(label: label, selected: status == value, onSelected: () => setState(() => _status = value)),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (items.isEmpty)
              AdminSurface(
                child: StatusMessage(
                  icon: status == null ? Icons.task_alt : Icons.filter_alt_off_outlined,
                  title: status == null ? widget.emptyTitle : l10n.queueEmpty,
                  message: status == null ? widget.emptyMessage : l10n.queueEmptyHint,
                ),
              )
            else
              for (final (index, item) in items.indexed) ...[
                if (index > 0) const SizedBox(height: AppSpacing.md - 4),
                widget.itemBuilder(item),
              ],
          ],
        );
      },
    );
  }
}

/// A tappable row card: icon, title, detail lines and a status pill.
class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.icon,
    required this.title,
    required this.lines,
    required this.status,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final List<(IconData, String)> lines;
  final Widget status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final metaStyle = textTheme.bodyLarge?.copyWith(color: AppColors.muted, fontSize: 15);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md + 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(color: AppColors.tealSoft, borderRadius: BorderRadius.circular(12)),
                child: SizedBox.square(dimension: 44, child: Icon(icon, color: AppColors.teal)),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    for (final (lineIcon, text) in lines) ...[
                      const SizedBox(height: 4),
                      IconLabel(icon: lineIcon, text: text, style: metaStyle),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    status,
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.onTap});

  final VerificationRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subject = request.boatName ?? request.captainName;
    final type = request.documentType;
    return _ItemCard(
      icon: request.kind.icon,
      title: subject == null ? request.kind.label(l10n) : '${request.kind.label(l10n)} · $subject',
      lines: [
        (Icons.storefront_outlined, request.businessName),
        (Icons.person_outline, request.ownerName),
        if (type != null) (Icons.description_outlined, type.label(l10n)),
        (Icons.event_outlined, l10n.submittedOn(DateFormat.yMMMd(l10n.localeName).format(request.submittedAt.toLocal()))),
      ],
      status: request.isRenewal
          ? StatusPill(label: l10n.documentRenewal, icon: Icons.autorenew, color: AppColors.navyLight)
          : StatusPill(label: l10n.verificationPending, icon: Icons.hourglass_top, color: AppColors.gold),
      onTap: onTap,
    );
  }
}

class _OwnerCard extends StatelessWidget {
  const _OwnerCard({required this.owner, required this.onTap});

  final OwnerOverview owner;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, color) = owner.status.style;
    return _ItemCard(
      icon: Icons.storefront_outlined,
      title: localized(owner.businessName, owner.businessNameEn, l10n.localeName),
      lines: [
        (Icons.person_outline, owner.ownerName),
        (Icons.inventory_2_outlined, l10n.ownerCounts(owner.boats, owner.captains, owner.publishedListings)),
      ],
      status: StatusPill(label: owner.status.label(l10n), icon: icon, color: color),
      onTap: onTap,
    );
  }
}

class _BoatCard extends StatelessWidget {
  const _BoatCard({required this.boat, required this.onTap});

  final AdminBoat boat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, color) = boat.status.style;
    return _ItemCard(
      icon: Icons.directions_boat_outlined,
      title: boat.name,
      lines: [
        (Icons.storefront_outlined, boat.businessName),
        (Icons.tag, boat.registrationNumber),
        (Icons.people_outline, l10n.passengers(boat.capacity)),
      ],
      status: StatusPill(label: boat.status.label(l10n), icon: icon, color: color),
      onTap: onTap,
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.item, required this.onTap});

  final ModerationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ItemCard(
      icon: Icons.sailing_outlined,
      title: item.title,
      lines: [
        (Icons.storefront_outlined, item.businessName),
        (Icons.category_outlined, item.category.label(l10n)),
        if (item.boatName != null) (Icons.directions_boat_outlined, item.boatName!),
      ],
      status: Align(alignment: AlignmentDirectional.centerStart, child: ListingStatusBadge(status: item.status)),
      onTap: onTap,
    );
  }
}
