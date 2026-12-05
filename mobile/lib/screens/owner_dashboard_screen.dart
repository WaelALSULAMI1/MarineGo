import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/listing_messages.dart';
import '../models/owner_listing.dart';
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
import '../widgets/trip_image.dart';
import 'listing_form_screen.dart';
import 'owner_listing_screen.dart';
import 'verification_screen.dart';

/// The boat owner's home: their listings from `GET /owner/listings`, counts by status and the create action.
class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key, required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late Future<List<OwnerListing>> _listings = _load();
  late Future<OwnerSummary> _summary = widget.auth.ownerSummary();

  Future<List<OwnerListing>> _load() => widget.auth.authorized((api, idToken) => api.fetchOwnerListings(idToken));

  void _reload() {
    setState(() {
      _listings = _load();
      _summary = widget.auth.ownerSummary();
    });
  }

  Future<void> _openVerification() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => VerificationScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await _listings;
    } on Object {
      // The error is shown by the FutureBuilder.
    }
  }

  Future<void> _create() async {
    final created = await Navigator.of(context).push<OwnerListing>(
      MaterialPageRoute(
        builder: (context) => ListingFormScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
    if (created != null && mounted) {
      _reload();
    }
  }

  Future<void> _open(OwnerListing listing) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => OwnerListingScreen(
          auth: widget.auth,
          listing: listing,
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
        title: Text(l10n.ownerDashboardTitle, overflow: TextOverflow.ellipsis),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      floatingActionButton: ListenableBuilder(
        listenable: widget.auth,
        builder: (context, _) => widget.auth.profile?.role == UserRole.boatOwner
            ? FloatingActionButton.extended(
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: Text(l10n.newListing),
              )
            : const SizedBox.shrink(),
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.boatOwner,
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              _DashboardHeader(profile: widget.auth.profile!),
              const SizedBox(height: AppSpacing.md),
              CenteredContent(child: _VerificationCard(summary: _summary, onOpen: _openVerification)),
              const SizedBox(height: AppSpacing.md),
              CenteredContent(
                child: FutureBuilder<List<OwnerListing>>(
                  future: _listings,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return StatusMessage.loading(message: l10n.loadingListings);
                    }
                    if (snapshot.hasError) {
                      return StatusMessage(
                        icon: Icons.cloud_off_outlined,
                        title: l10n.listingsLoadFailed,
                        message: listingFailureText(snapshot.error!, l10n),
                        actionLabel: l10n.retry,
                        onAction: _reload,
                      );
                    }
                    return _DashboardContent(
                      listings: snapshot.requireData,
                      onCreate: _create,
                      onOpen: _open,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final verified = profile.verifiedOperator ?? false;
    const onNavy = TextStyle(color: Colors.white);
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
              if (profile.businessName != null) ...[
                const SizedBox(height: AppSpacing.xs),
                IconLabel(
                  icon: Icons.storefront_outlined,
                  text: profile.businessName!,
                  style: textTheme.titleMedium?.copyWith(color: Colors.white),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Icon(
                    verified ? Icons.verified : Icons.pending_outlined,
                    size: 18,
                    color: verified ? AppColors.mint : AppColors.cyan,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      verified ? l10n.operatorVerified : l10n.operatorNotVerified,
                      style: onNavy.copyWith(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The owner's verification status with the way to "My Verification", where identity, boats and captains
/// are verified before trips can be published.
class _VerificationCard extends StatelessWidget {
  const _VerificationCard({required this.summary, required this.onOpen});

  final Future<OwnerSummary> summary;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: FutureBuilder<OwnerSummary>(
            future: summary,
            builder: (context, snapshot) {
              final status = snapshot.data?.verificationStatus;
              final (icon, color) = status?.style ?? (Icons.shield_outlined, AppColors.muted);
              return Row(
                children: [
                  Icon(icon, color: color, size: 32),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.verificationTitle, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          status == null
                              ? l10n.verificationCardHint
                              : l10n.verificationStatusLine(status.label(l10n)),
                          style: textTheme.bodyMedium?.copyWith(color: color == AppColors.muted ? null : color),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Icon(Icons.chevron_right, color: AppColors.ocean),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.listings, required this.onCreate, required this.onOpen});

  final List<OwnerListing> listings;
  final VoidCallback onCreate;
  final ValueChanged<OwnerListing> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListingCounts(listings: listings),
        const SizedBox(height: AppSpacing.lg),
        Text(l10n.myListings, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        if (listings.isEmpty)
          StatusMessage(
            icon: Icons.directions_boat_outlined,
            title: l10n.noListingsYet,
            message: l10n.noListingsYetHint,
            actionLabel: l10n.createFirstListing,
            onAction: onCreate,
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= Breakpoints.desktop ? 2 : 1;
              final width = ((constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns).floorToDouble();
              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  for (final listing in listings)
                    SizedBox(
                      width: width,
                      child: OwnerListingCard(listing: listing, onTap: () => onOpen(listing)),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// Total and per-status counters. Two per row on phones, all in one row on desktop.
class ListingCounts extends StatelessWidget {
  const ListingCounts({super.key, required this.listings});

  final List<OwnerListing> listings;

  static int columnsFor(double width) {
    if (width >= Breakpoints.desktop) {
      return 5;
    }
    return width >= Breakpoints.tablet ? 3 : 2;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final counters = [
      (l10n.listingsTotal, listings.length, Icons.list_alt, AppColors.ocean),
      for (final status in ListingStatus.values)
        (
          status.countLabel(l10n),
          listings.where((listing) => listing.status == status).length,
          ListingStatusBadge.styleOf(status).$1,
          ListingStatusBadge.styleOf(status).$2,
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = columnsFor(constraints.maxWidth);
        final width = ((constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns).floorToDouble();
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (label, count, icon, color) in counters)
              SizedBox(
                width: width,
                child: CountTile(label: label, count: count, icon: icon, color: color),
              ),
          ],
        );
      },
    );
  }
}

class OwnerListingCard extends StatelessWidget {
  const OwnerListingCard({super.key, required this.listing, required this.onTap});

  final OwnerListing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(dimension: 72, child: TripImage(assetPath: listing.imageAsset)),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ListingStatusBadge(status: listing.status),
                        Text(listing.category.label(l10n), style: textTheme.bodySmall),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      listing.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    IconLabel(icon: Icons.place_outlined, text: listing.localizedMarina(locale)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.xs,
                      children: [
                        IconLabel(icon: Icons.schedule, text: listingScheduleText(listing, l10n)),
                        IconLabel(icon: Icons.people_outline, text: l10n.passengers(listing.capacity)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      priceWithUnit(listing.priceSar, listing.bookingType, l10n),
                      style: textTheme.titleSmall?.copyWith(color: AppColors.ocean, fontWeight: FontWeight.bold),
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
