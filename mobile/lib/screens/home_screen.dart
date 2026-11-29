import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/centered_content.dart';
import '../widgets/connection_status_card.dart';
import '../widgets/language_button.dart';
import '../widgets/notice_banner.dart';
import '../widgets/status_message.dart';
import '../widgets/trip_card.dart';
import 'account_screen.dart';
import 'admin_dashboard_screen.dart';
import 'owner_dashboard_screen.dart';
import 'trip_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.apiClient,
    required this.auth,
    required this.onToggleLanguage,
  });

  final ApiClient apiClient;
  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  late Future<List<Trip>> _trips = widget.apiClient.fetchTrips();
  TripCategory? _category;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _trips = widget.apiClient.fetchTrips();
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() => _category = null);
  }

  void _openTrip(Trip trip) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => TripDetailsScreen(
          trip: trip,
          apiClient: widget.apiClient,
          onToggleLanguage: widget.onToggleLanguage,
        ),
      ),
    );
  }

  void _openAccount() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AccountScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
  }

  void _openDashboard() {
    final isAdmin = widget.auth.profile?.role == UserRole.administrator;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => isAdmin
            ? AdminDashboardScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage)
            : OwnerDashboardScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.sailing, color: AppColors.cyan),
            const SizedBox(width: AppSpacing.sm),
            Flexible(child: Text(l10n.appTitle, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          ListenableBuilder(
            listenable: widget.auth,
            builder: (context, _) => switch (widget.auth.profile?.role) {
              UserRole.boatOwner => IconButton(
                  tooltip: l10n.ownerDashboardTitle,
                  color: Colors.white,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.dashboard_outlined),
                  onPressed: _openDashboard,
                ),
              UserRole.administrator => IconButton(
                  tooltip: l10n.adminDashboardTitle,
                  color: Colors.white,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.fact_check_outlined),
                  onPressed: _openDashboard,
                ),
              _ => const SizedBox.shrink(),
            },
          ),
          ListenableBuilder(
            listenable: widget.auth,
            // Guests get a labelled sign-in button. Everyone else, including a session that is still
            // being restored, gets the account icon, so a returning user is never shown as signed out.
            builder: (context, _) => widget.auth.status == SessionStatus.signedOut
                ? TextButton.icon(
                    onPressed: _openAccount,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                    ),
                    icon: const Icon(Icons.login),
                    label: Text(l10n.signIn),
                  )
                : IconButton(
                    tooltip: l10n.account,
                    color: Colors.white,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.account_circle),
                    onPressed: _openAccount,
                  ),
          ),
          LanguageButton(onPressed: widget.onToggleLanguage),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          _SearchHeader(
            auth: widget.auth,
            controller: _searchController,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.md),
          CenteredContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConnectionStatusCard(apiClient: widget.apiClient),
                const SizedBox(height: AppSpacing.md),
                FutureBuilder<List<Trip>>(
                  future: _trips,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return StatusMessage.loading(message: l10n.loadingTrips);
                    }
                    if (snapshot.hasError) {
                      return StatusMessage(
                        icon: Icons.cloud_off_outlined,
                        title: l10n.tripsLoadFailed,
                        message: l10n.tripsLoadFailedHint,
                        actionLabel: l10n.retry,
                        onAction: _reload,
                      );
                    }
                    final trips = snapshot.requireData;
                    if (trips.isEmpty) {
                      return StatusMessage(
                        icon: Icons.directions_boat_outlined,
                        title: l10n.noTripsAvailable,
                        message: l10n.noTripsAvailableHint,
                      );
                    }
                    return _TripResults(
                      trips: trips,
                      query: _searchController.text,
                      category: _category,
                      onCategorySelected: (category) => setState(() => _category = category),
                      onClearFilters: _clearFilters,
                      onTripSelected: _openTrip,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TripResults extends StatelessWidget {
  const _TripResults({
    required this.trips,
    required this.query,
    required this.category,
    required this.onCategorySelected,
    required this.onClearFilters,
    required this.onTripSelected,
  });

  final List<Trip> trips;
  final String query;
  final TripCategory? category;
  final ValueChanged<TripCategory?> onCategorySelected;
  final VoidCallback onClearFilters;
  final ValueChanged<Trip> onTripSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final categories = TripCategory.values.where((value) => trips.any((trip) => trip.category == value));
    final visible = trips
        .where((trip) => category == null || trip.category == category)
        .where((trip) => trip.matches(query, l10n.localeName))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CategoryFilter(categories: categories, selected: category, onSelected: onCategorySelected),
        if (trips.any((trip) => trip.isShowcase)) ...[
          const SizedBox(height: AppSpacing.md),
          NoticeBanner(message: l10n.showcaseNotice),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text(l10n.tripsFound(visible.length), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.md),
        if (visible.isEmpty)
          StatusMessage(
            icon: Icons.search_off,
            title: l10n.noTripsFound,
            actionLabel: l10n.clearFilters,
            onAction: onClearFilters,
          )
        else
          TripGrid(trips: visible, onTripSelected: onTripSelected),
      ],
    );
  }
}

class _SearchHeader extends StatelessWidget {
  const _SearchHeader({required this.auth, required this.controller, required this.onChanged});

  final AuthController auth;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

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
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
        child: CenteredContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The greeting uses the first name from the profile loaded through GET /me and disappears
              // as soon as the user signs out. Visitors who are not signed in only see the tagline.
              ListenableBuilder(
                listenable: auth,
                builder: (context, _) {
                  final profile = auth.profile;
                  if (profile == null) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      l10n.welcomeGreeting(profile.firstName),
                      style: textTheme.headlineSmall?.copyWith(color: Colors.white),
                    ),
                  );
                },
              ),
              Text(
                l10n.homeTagline,
                style: textTheme.titleLarge?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.searchHint,
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryFilter extends StatelessWidget {
  const _CategoryFilter({required this.categories, required this.selected, required this.onSelected});

  final Iterable<TripCategory> categories;
  final TripCategory? selected;
  final ValueChanged<TripCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = <(TripCategory?, String)>[
      (null, l10n.categoryAll),
      for (final category in categories) (category, category.label(l10n)),
    ];

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final (category, label) in options)
          ChoiceChip(
            label: Text(label),
            selected: selected == category,
            onSelected: (_) => onSelected(category),
            labelStyle: TextStyle(
              color: selected == category ? Colors.white : AppColors.navy,
            ),
          ),
      ],
    );
  }
}

class TripGrid extends StatelessWidget {
  const TripGrid({super.key, required this.trips, required this.onTripSelected});

  final List<Trip> trips;
  final ValueChanged<Trip> onTripSelected;

  static int columnsFor(double width) {
    if (width >= Breakpoints.desktop) {
      return 3;
    }
    return width >= Breakpoints.tablet ? 2 : 1;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = columnsFor(constraints.maxWidth);
        final cardWidth =
            ((constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns).floorToDouble();
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            for (final trip in trips)
              SizedBox(
                width: cardWidth,
                child: TripCard(trip: trip, onTap: () => onTripSelected(trip)),
              ),
          ],
        );
      },
    );
  }
}
