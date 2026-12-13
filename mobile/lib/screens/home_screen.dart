import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/booking_messages.dart';
import '../l10n/formatters.dart';
import '../models/booking.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/centered_content.dart';
import '../widgets/connection_status_card.dart';
import '../widgets/language_button.dart';
import '../widgets/status_message.dart';
import '../widgets/trip_card.dart';
import 'account_screen.dart';
import 'admin_dashboard_screen.dart';
import 'my_bookings_screen.dart';
import 'notifications_screen.dart';
import 'owner_dashboard_screen.dart';
import 'trip_details_screen.dart';

/// Typing pauses this long before the search is sent, so each keystroke does not query the server.
const searchDebounce = Duration(milliseconds: 400);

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
  TripFilters _filters = const TripFilters();
  late Future<List<Trip>> _trips = _loadTrips(_filters);
  late Future<TripFilterOptions> _options = _loadOptions();
  Timer? _debounce;

  // A request can fail before the next frame subscribes its FutureBuilder. Marking the future as handled
  // keeps that from being reported as an uncaught error; the FutureBuilder still receives the error.
  Future<List<Trip>> _loadTrips(TripFilters filters) => widget.apiClient.fetchTrips(filters)..ignore();

  Future<TripFilterOptions> _loadOptions() => widget.apiClient.fetchTripFilterOptions()..ignore();

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<TripFilterOptions> _reloadOptions() {
    setState(() {
      _options = _loadOptions();
    });
    return _options;
  }

  void _reload() {
    setState(() {
      _trips = _loadTrips(_filters);
      _options = _loadOptions();
    });
  }

  /// The server does all searching and filtering; the app only sends the chosen values.
  void _apply(TripFilters filters) {
    _debounce?.cancel();
    if (filters.query != _searchController.text) {
      _searchController.text = filters.query;
    }
    setState(() {
      _filters = filters;
      _trips = _loadTrips(filters);
    });
  }

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(searchDebounce, () => _apply(_filters.copyWith(query: text)));
    setState(() {}); // Shows or hides the clear button.
  }

  void _clearFilters() => _apply(const TripFilters());

  Future<void> _openFilterSheet() async {
    final chosen = await showModalBottomSheet<TripFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (context) => FilterSheet(filters: _filters, options: _options, onReload: _reloadOptions),
    );
    if (chosen != null) {
      _apply(chosen);
    }
  }

  void _openTrip(Trip trip) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => TripDetailsScreen(
          trip: trip,
          apiClient: widget.apiClient,
          auth: widget.auth,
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

  void _openMyBookings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => MyBookingsScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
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
            builder: (context, _) => widget.auth.profile == null
                ? const SizedBox.shrink()
                : NotificationBell(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
          ),
          ListenableBuilder(
            listenable: widget.auth,
            builder: (context, _) => switch (widget.auth.profile?.role) {
              UserRole.customer => IconButton(
                  tooltip: l10n.myBookings,
                  color: Colors.white,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.confirmation_number_outlined),
                  onPressed: _openMyBookings,
                ),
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
            onChanged: _onSearchChanged,
            onSubmitted: (text) => _apply(_filters.copyWith(query: text)),
            onClear: () => _apply(_filters.copyWith(query: '')),
          ),
          const SizedBox(height: AppSpacing.md),
          CenteredContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConnectionStatusCard(apiClient: widget.apiClient),
                FutureBuilder<TripFilterOptions>(
                  future: _options,
                  builder: (context, snapshot) => _CategoryFilter(
                    // Without the options, every category is offered; the server still filters correctly.
                    categories: snapshot.hasData ? snapshot.requireData.tripTypes : TripCategory.values,
                    selected: _filters.category,
                    onSelected: (category) => _apply(_filters.copyWith(category: () => category)),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _ActiveFilters(
                  filters: _filters,
                  options: _options,
                  onChanged: _apply,
                  onOpenSheet: _openFilterSheet,
                ),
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
                      return _filters.isEmpty
                          ? StatusMessage(
                              icon: Icons.directions_boat_outlined,
                              title: l10n.noTripsAvailable,
                              message: l10n.noTripsAvailableHint,
                            )
                          : StatusMessage(
                              icon: Icons.search_off,
                              title: l10n.noTripsFound,
                              actionLabel: l10n.clearFilters,
                              onAction: _clearFilters,
                            );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(l10n.tripsFound(trips.length), style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.md),
                        TripGrid(trips: trips, onTripSelected: _openTrip),
                      ],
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

class _SearchHeader extends StatelessWidget {
  const _SearchHeader({
    required this.auth,
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final AuthController auth;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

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
                onSubmitted: onSubmitted,
                textInputAction: TextInputAction.search,
                maxLength: 100,
                decoration: InputDecoration(
                  hintText: l10n.searchHint,
                  counterText: '',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: controller.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.removeFilter,
                          icon: const Icon(Icons.close),
                          onPressed: onClear,
                        ),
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
      // A chosen category stays visible even if the options no longer list it.
      if (selected != null && !categories.contains(selected)) (selected, selected!.label(l10n)),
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

/// The filters button with the number of filters set, a removable chip for each one, and "clear all".
class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters({
    required this.filters,
    required this.options,
    required this.onChanged,
    required this.onOpenSheet,
  });

  final TripFilters filters;
  final Future<TripFilterOptions> options;
  final ValueChanged<TripFilters> onChanged;
  final VoidCallback onOpenSheet;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final count = filters.sheetFilterCount;
    return FutureBuilder<TripFilterOptions>(
      future: options,
      builder: (context, snapshot) {
        final marinaName = snapshot.data?.marinas
                .where((marina) => marina.name == filters.marina)
                .map((marina) => marina.localizedName(locale))
                .firstOrNull ??
            filters.marina;
        final chips = <(String, TripFilters)>[
          if (filters.query.trim().isNotEmpty) (l10n.chipSearch(filters.query.trim()), filters.copyWith(query: '')),
          if (marinaName != null) (marinaName, filters.copyWith(marina: () => null)),
          if (filters.bookingType != null)
            (filters.bookingType!.label(l10n), filters.copyWith(bookingType: () => null)),
          if (filters.hasPriceRange)
            (
              l10n.chipPriceRange(
                formatPrice(filters.minPrice ?? 0, locale),
                filters.maxPrice == null ? '∞' : formatPrice(filters.maxPrice!, locale),
              ),
              filters.copyWith(priceRange: (null, null)),
            ),
          if (filters.minCapacity != null)
            (l10n.chipMinCapacity(filters.minCapacity!), filters.copyWith(minCapacity: () => null)),
        ];
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              backgroundColor: AppColors.teal,
              child: OutlinedButton.icon(
                onPressed: onOpenSheet,
                style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44)),
                icon: const Icon(Icons.tune),
                label: Text(l10n.filtersButton),
              ),
            ),
            for (final (label, without) in chips)
              InputChip(
                label: Text(label),
                onDeleted: () => onChanged(without),
                deleteButtonTooltipMessage: l10n.removeFilter,
                materialTapTargetSize: MaterialTapTargetSize.padded,
              ),
            if (chips.length > 1 || (chips.isNotEmpty && filters.category != null))
              TextButton(
                onPressed: () => onChanged(const TripFilters()),
                style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
                child: Text(l10n.clearAllFilters),
              ),
          ],
        );
      },
    );
  }
}

/// Marina, booking type, price range and minimum passengers. Returns the chosen filters, or null if dismissed.
class FilterSheet extends StatefulWidget {
  const FilterSheet({super.key, required this.filters, required this.options, required this.onReload});

  final TripFilters filters;
  final Future<TripFilterOptions> options;

  /// Requests the options again after a failure.
  final Future<TripFilterOptions> Function() onReload;

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late TripFilters _draft = widget.filters;
  late Future<TripFilterOptions> _options = widget.options;

  static const _capacitySteps = [2, 4, 6, 10, 20];

  void _reloadOptions() {
    setState(() {
      _options = widget.onReload();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return FutureBuilder<TripFilterOptions>(
      future: _options,
      builder: (context, snapshot) {
        final options = snapshot.data;
        final Widget body;
        if (snapshot.connectionState != ConnectionState.done) {
          body = StatusMessage.loading(message: l10n.loadingTrips);
        } else if (options == null) {
          body = StatusMessage(
            icon: Icons.cloud_off_outlined,
            title: l10n.filterOptionsFailed,
            actionLabel: l10n.retry,
            onAction: _reloadOptions,
          );
        } else {
          body = _fields(options, l10n);
        }
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.filterSheetTitle, style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: AppSpacing.md),
                body,
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(
                        () => _draft = TripFilters(query: _draft.query, category: _draft.category),
                      ),
                      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                      child: Text(l10n.filterReset),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(_draft),
                        style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
                        child: Text(l10n.filterApply),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _fields(TripFilterOptions options, AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    final locale = l10n.localeName;
    final minPrice = options.minPriceSar?.floorToDouble();
    final maxPrice = options.maxPriceSar?.ceilToDouble();
    final maxCapacity = options.maxCapacity ?? 0;
    final steps = _capacitySteps.where((step) => step <= maxCapacity).toList();
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(text, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(l10n.filterMarina),
        DropdownButtonFormField<String?>(
          initialValue: options.marinas.any((marina) => marina.name == _draft.marina) ? _draft.marina : null,
          isExpanded: true,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.place_outlined),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          ),
          items: [
            DropdownMenuItem(value: null, child: Text(l10n.filterAnyMarina)),
            for (final marina in options.marinas)
              DropdownMenuItem(
                value: marina.name,
                child: Text(marina.localizedName(locale), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) => setState(() => _draft = _draft.copyWith(marina: () => value)),
        ),
        const SizedBox(height: AppSpacing.lg),
        heading(l10n.filterBookingType),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (value, label) in <(BookingType?, String)>[
              (null, l10n.categoryAll),
              (BookingType.shared, l10n.bookingShared),
              (BookingType.fullCharter, l10n.bookingFullCharter),
            ])
              FilterPill(
                label: label,
                selected: _draft.bookingType == value,
                onSelected: () => setState(() => _draft = _draft.copyWith(bookingType: () => value)),
              ),
          ],
        ),
        if (minPrice != null && maxPrice != null && maxPrice > minPrice) ...[
          const SizedBox(height: AppSpacing.lg),
          heading(l10n.filterPrice),
          _PriceRange(
            min: minPrice,
            max: maxPrice,
            draft: _draft,
            onChanged: (range) => setState(() => _draft = _draft.copyWith(priceRange: range)),
          ),
        ],
        if (steps.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          heading(l10n.filterMinCapacity),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              FilterPill(
                label: l10n.filterAnyCapacity,
                selected: _draft.minCapacity == null,
                onSelected: () => setState(() => _draft = _draft.copyWith(minCapacity: () => null)),
              ),
              for (final step in steps)
                FilterPill(
                  label: l10n.chipMinCapacity(step),
                  selected: _draft.minCapacity == step,
                  onSelected: () => setState(() => _draft = _draft.copyWith(minCapacity: () => step)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// A price range slider over the visible trips' prices. The full range means no price filter at all.
class _PriceRange extends StatelessWidget {
  const _PriceRange({required this.min, required this.max, required this.draft, required this.onChanged});

  final double min;
  final double max;
  final TripFilters draft;
  final ValueChanged<(num?, num?)> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final textTheme = Theme.of(context).textTheme;
    final values = RangeValues(
      (draft.minPrice?.toDouble() ?? min).clamp(min, max),
      (draft.maxPrice?.toDouble() ?? max).clamp(min, max),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.chipPriceRange(formatPrice(values.start.round(), locale), formatPrice(values.end.round(), locale)),
          style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
        RangeSlider(
          values: values,
          min: min,
          max: max,
          divisions: ((max - min) / 10).ceil().clamp(1, 200),
          labels: RangeLabels(sar(values.start.round(), l10n), sar(values.end.round(), l10n)),
          onChanged: (range) {
            final start = range.start.roundToDouble();
            final end = range.end.roundToDouble();
            onChanged((start <= min ? null : start.round(), end >= max ? null : end.round()));
          },
        ),
        Text(l10n.filterPriceNote, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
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
