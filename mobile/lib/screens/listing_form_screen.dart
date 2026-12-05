import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/formatters.dart';
import '../l10n/listing_messages.dart';
import '../models/owner_listing.dart';
import '../models/user_profile.dart';
import '../models/trip.dart';
import '../models/verification.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../services/listing_validators.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_fields.dart';
import '../widgets/centered_content.dart';
import '../widgets/language_button.dart';
import '../widgets/notice_banner.dart';
import '../widgets/role_gate.dart';
import '../widgets/trip_image.dart';
import 'verification_screen.dart';

/// Creates a new draft, or edits [existing], in three tabs: trip details, amenities, and review and publish.
/// Every field stays mounted while another tab is shown, so nothing is lost and one form validates them all.
/// Returns the saved listing to the previous screen.
class ListingFormScreen extends StatefulWidget {
  const ListingFormScreen({super.key, required this.auth, required this.onToggleLanguage, this.existing});

  final AuthController auth;
  final VoidCallback onToggleLanguage;
  final OwnerListing? existing;

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late final _tabs = TabController(length: 3, vsync: this)..addListener(_onTab);

  /// The listing as last saved: [ListingFormScreen.existing], or the draft created here before a refused publish.
  late OwnerListing? _saved = widget.existing;
  late final _title = TextEditingController(text: _saved?.title);
  late final _description = TextEditingController(text: _saved?.description);
  late final _boatDetails = TextEditingController(text: _saved?.boatDetails);
  late final _price = TextEditingController(text: _saved == null ? null : formatApiPrice(_saved!.price));
  late final _capacity = TextEditingController(text: _saved?.capacity.toString());
  late int? _marinaId = _saved?.marinaId;
  late int? _boatId = _saved?.boatId;
  late int? _captainId = _saved?.captainId;
  late final Set<Amenity> _amenities = {...?_saved?.amenities};
  late Future<List<RegisteredMarina>> _marinas = _loadMarinas();
  late Future<(List<Boat>, List<Captain>)> _fleet = _loadFleet();
  late TripCategory? _category = _saved?.category;
  late BookingType _bookingType = _saved?.bookingType ?? BookingType.shared;
  late TimeOfDay? _start = _saved?.startTime;
  late TimeOfDay? _end = _saved?.endTime;
  late String? _cover = _saved?.coverImage;
  var _autovalidate = AutovalidateMode.disabled;
  bool _submitted = false;
  bool _busy = false;
  String? _failure;

  /// "150.00" is shown as "150", and "150.50" as "150.5" stays exact.
  static String formatApiPrice(String price) {
    final value = num.parse(price);
    return value % 1 == 0 ? value.toInt().toString() : price;
  }

  Future<List<RegisteredMarina>> _loadMarinas() => widget.auth.authorized((api, idToken) => api.fetchMarinas(idToken));

  Future<(List<Boat>, List<Captain>)> _loadFleet() async {
    final boats = widget.auth.authorized((api, idToken) => api.fetchBoats(idToken));
    final captains = widget.auth.authorized((api, idToken) => api.fetchCaptains(idToken));
    return (await boats, await captains);
  }

  void _onTab() {
    if (!_tabs.indexIsChanging && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    for (final controller in [_title, _description, _boatDetails, _price, _capacity]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _optional(TextEditingController controller, {bool multiline = false}) {
    final text = normalizeListingText(controller.text, multiline: multiline);
    return text.isEmpty ? null : text;
  }

  Future<void> _pickTime({required bool start}) async {
    final current = start ? _start : _end;
    final fallback = start ? const TimeOfDay(hour: 8, minute: 0) : _addHours(_start, 2);
    final picked = await showTimePicker(context: context, initialTime: current ?? fallback);
    if (picked != null && mounted) {
      setState(() => start ? _start = picked : _end = picked);
    }
  }

  static TimeOfDay _addHours(TimeOfDay? time, int hours) {
    final base = time ?? const TimeOfDay(hour: 8, minute: 0);
    return TimeOfDay(hour: (base.hour + hours).clamp(0, 23), minute: base.minute);
  }

  Future<void> _openVerification() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => VerificationScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
    if (mounted) {
      setState(() => _fleet = _loadFleet());
    }
  }

  /// Saves the listing as a draft and, with [publish], publishes it. A refused publish keeps the owner here,
  /// on the review tab, with the server's reasons.
  Future<void> _save({required bool publish}) async {
    if (_busy) {
      return; // A second tap while saving must not create a second listing.
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _submitted = true;
      _autovalidate = AutovalidateMode.onUserInteraction;
      _failure = null;
    });
    final fieldsValid = _formKey.currentState!.validate();
    final marinaId = _marinaId;
    if (!fieldsValid || marinaId == null || validateSchedule(_start, _end) != null) {
      setState(() => _failure = l10n.formHasErrors);
      _tabs.animateTo(0);
      return;
    }
    final draft = ListingDraft(
      title: normalizeListingText(_title.text),
      description: normalizeListingText(_description.text, multiline: true),
      boatDetails: _optional(_boatDetails, multiline: true),
      amenities: [for (final amenity in Amenity.values) if (_amenities.contains(amenity)) amenity],
      category: _category!,
      bookingType: _bookingType,
      price: normalizeNumber(_price.text),
      capacity: int.parse(normalizeNumber(_capacity.text)),
      marinaId: marinaId,
      boatId: _boatId,
      captainId: _captainId,
      startTime: _start!,
      endTime: _end!,
      coverImage: _cover,
    );
    setState(() => _busy = true);
    try {
      final previous = _saved;
      var saved = await widget.auth.authorized(
        (api, idToken) => previous == null ? api.createListing(idToken, draft) : api.updateListing(idToken, previous.id, draft),
      );
      _saved = saved;
      if (publish) {
        try {
          saved = await widget.auth.authorized(
            (api, idToken) => api.changeListingStatus(idToken, saved.id, ListingAction.publish),
          );
        } on ApiException catch (error) {
          if (error.statusCode != 409) {
            rethrow;
          }
          final refreshed = await widget.auth.authorized((api, idToken) => api.fetchOwnerListing(idToken, saved.id));
          if (mounted) {
            setState(() {
              _saved = refreshed;
              _failure = l10n.publishBlockedNotice;
            });
            _tabs.animateTo(2);
          }
          return;
        }
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(publish ? l10n.listingPublished : l10n.listingSaved)),
      );
      Navigator.of(context).pop(saved);
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _failure = listingFailureText(error, l10n));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canPublish = _saved == null || _saved!.status == ListingStatus.draft;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? l10n.createListingTitle : l10n.editListingTitle),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: [
            Tab(icon: const Icon(Icons.sailing_outlined), text: l10n.tabTripDetails),
            Tab(icon: const Icon(Icons.room_service_outlined), text: l10n.tabAmenities),
            Tab(icon: const Icon(Icons.fact_check_outlined), text: l10n.tabReviewPublish),
          ],
        ),
      ),
      body: RoleGate(
        auth: widget.auth,
        role: UserRole.boatOwner,
        builder: (context) => Form(
          key: _formKey,
          autovalidateMode: _autovalidate,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            children: [
              CenteredContent(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (index, tab) in [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  NoticeBanner(message: l10n.draftSaveNote),
                                  const SizedBox(height: AppSpacing.md),
                                  _basicsSection(l10n),
                                  const SizedBox(height: AppSpacing.md),
                                  _boatAndPriceSection(l10n),
                                  const SizedBox(height: AppSpacing.md),
                                  _marinaAndScheduleSection(l10n),
                                  const SizedBox(height: AppSpacing.md),
                                  _coverSection(l10n),
                                ],
                              ),
                              _amenitiesSection(l10n),
                              _reviewSection(l10n),
                            ].indexed)
                              // Hidden tabs stay mounted (and validated) but are not shown or focusable.
                              Visibility(
                                visible: index == _tabs.index,
                                maintainState: true,
                                child: tab,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (_failure != null) ...[
                          FormErrorText(message: _failure!),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.sm,
                          alignment: WrapAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _busy ? null : () => _save(publish: false),
                              icon: const Icon(Icons.save_outlined),
                              label: Text(_saved?.status == ListingStatus.draft || _saved == null
                                  ? l10n.saveDraft
                                  : l10n.saveChanges),
                            ),
                            if (canPublish)
                              SubmitButton(label: l10n.publishListing, busy: _busy, onPressed: () => _save(publish: true)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _text(
    TextEditingController controller, {
    required String label,
    required String? Function(String?) validator,
    String? helper,
    IconData? icon,
    bool multiline = false,
    TextDirection? direction,
    TextInputType? keyboard,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_busy,
      validator: validator,
      minLines: multiline ? 3 : 1,
      maxLines: multiline ? 8 : 1,
      keyboardType: keyboard ?? (multiline ? TextInputType.multiline : TextInputType.text),
      textInputAction: multiline ? TextInputAction.newline : TextInputAction.next,
      textDirection: direction,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 3,
        errorMaxLines: 3,
        alignLabelWithHint: multiline,
        prefixIcon: icon == null ? null : Icon(icon),
        border: multiline ? OutlineInputBorder(borderRadius: BorderRadius.circular(16)) : null,
      ),
    );
  }

  Widget _basicsSection(AppLocalizations l10n) {
    String? Function(String?) title() => listingValidator(
          (value) => validateListingText(value, min: ListingLimits.titleMin, max: ListingLimits.titleMax),
          l10n,
          min: ListingLimits.titleMin,
          max: ListingLimits.titleMax,
        );
    String? Function(String?) description() => listingValidator(
          (value) => validateListingText(value, min: ListingLimits.descriptionMin, max: ListingLimits.descriptionMax,
              multiline: true),
          l10n,
          min: ListingLimits.descriptionMin,
          max: ListingLimits.descriptionMax,
        );
    return _FormSection(
      title: l10n.sectionBasics,
      children: [
        _text(_title, label: l10n.listingTitleLabel, helper: l10n.singleLanguageHelper, icon: Icons.title, validator: title()),
        DropdownButtonFormField<TripCategory>(
          initialValue: _category,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.tripTypeLabel, prefixIcon: const Icon(Icons.category_outlined)),
          items: [
            for (final category in TripCategory.values)
              DropdownMenuItem(value: category, child: Text(category.label(l10n))),
          ],
          onChanged: _busy ? null : (value) => setState(() => _category = value),
          validator: (value) => value == null ? l10n.errorRequired : null,
        ),
        _text(
          _description,
          label: l10n.descriptionLabel,
          helper: l10n.descriptionHelper,
          multiline: true,
          validator: description(),
        ),
      ],
    );
  }

  Widget _boatAndPriceSection(AppLocalizations l10n) {
    return _FormSection(
      title: l10n.sectionBoatPricing,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.bookingTypeLabel, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<BookingType>(
              segments: [
                for (final type in BookingType.values) ButtonSegment(value: type, label: Text(type.label(l10n))),
              ],
              selected: {_bookingType},
              onSelectionChanged: _busy ? null : (selection) => setState(() => _bookingType = selection.single),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _bookingType == BookingType.shared ? l10n.bookingSharedHint : l10n.bookingFullCharterHint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted),
            ),
          ],
        ),
        _text(
          _price,
          label: l10n.priceFieldLabel,
          helper: _bookingType.priceUnit(l10n),
          icon: Icons.payments_outlined,
          direction: TextDirection.ltr,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          validator: listingValidator(validatePrice, l10n),
        ),
        _text(
          _capacity,
          label: l10n.capacityFieldLabel,
          icon: Icons.people_outline,
          direction: TextDirection.ltr,
          keyboard: TextInputType.number,
          validator: listingValidator(validateCapacity, l10n),
        ),
        _fleetFields(l10n),
        _text(
          _boatDetails,
          label: l10n.boatDetailsLabel,
          helper: l10n.boatDetailsHelper,
          multiline: true,
          validator: listingValidator(
            (value) => validateListingText(value,
                min: ListingLimits.boatDetailsMin, max: ListingLimits.boatDetailsMax, optional: true, multiline: true),
            l10n,
            min: ListingLimits.boatDetailsMin,
            max: ListingLimits.boatDetailsMax,
          ),
        ),
      ],
    );
  }

  /// The owner's boats and captains. A listing can be saved without them, but not published.
  Widget _fleetFields(AppLocalizations l10n) {
    return FutureBuilder<(List<Boat>, List<Captain>)>(
      future: _fleet,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Row(
            children: [
              Expanded(child: FormErrorText(message: l10n.fleetLoadFailed)),
              TextButton(
                onPressed: _busy ? null : () => setState(() => _fleet = _loadFleet()),
                child: Text(l10n.retry),
              ),
            ],
          );
        }
        final (boats, captains) = snapshot.data ?? (const <Boat>[], const <Captain>[]);
        final loaded = snapshot.hasData;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<int>(
              key: ValueKey(('boat', loaded)),
              initialValue: boats.any((boat) => boat.id == _boatId) ? _boatId : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.boatLabel, prefixIcon: const Icon(Icons.directions_boat_outlined)),
              items: [
                for (final boat in boats)
                  DropdownMenuItem(
                    value: boat.id,
                    child: Text('${boat.name} · ${boat.status.label(l10n)}', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _busy || !loaded ? null : (value) => setState(() => _boatId = value),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<int>(
              key: ValueKey(('captain', loaded)),
              initialValue: captains.any((captain) => captain.id == _captainId) ? _captainId : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.captainLabel, prefixIcon: const Icon(Icons.person_pin_outlined)),
              items: [
                for (final captain in captains)
                  DropdownMenuItem(
                    value: captain.id,
                    child: Text(
                      '${captain.isOwner ? l10n.captainIsOwner(captain.fullName) : captain.fullName}'
                      ' · ${captain.status.label(l10n)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _busy || !loaded ? null : (value) => setState(() => _captainId = value),
            ),
            if (loaded && (boats.isEmpty || captains.isEmpty)) ...[
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _busy ? null : _openVerification,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.registerFleetAction),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _amenitiesSection(AppLocalizations l10n) {
    return _FormSection(
      title: l10n.tabAmenities,
      children: [
        Text(l10n.amenitiesHelper, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final amenity in Amenity.values)
              FilterChip(
                avatar: Icon(amenity.icon, size: 18),
                label: Text(amenity.label(l10n)),
                selected: _amenities.contains(amenity),
                onSelected: _busy
                    ? null
                    : (selected) => setState(() => selected ? _amenities.add(amenity) : _amenities.remove(amenity)),
              ),
          ],
        ),
      ],
    );
  }

  /// What will be published, what is still missing, and why the server refused the last publish.
  Widget _reviewSection(AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    final blockers = _saved?.publishBlockers ?? const <PublishBlocker>[];
    Widget check(String label, bool done, [String? value]) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(done ? Icons.check_circle_outline : Icons.radio_button_unchecked,
                  size: 20, color: done ? AppColors.success : AppColors.gold),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(value == null ? label : '$label: $value', style: textTheme.bodyLarge)),
            ],
          ),
        );
    return FutureBuilder<(List<Boat>, List<Captain>)>(
      future: _fleet,
      builder: (context, snapshot) {
        final boat = snapshot.data?.$1.where((boat) => boat.id == _boatId).firstOrNull;
        final captain = snapshot.data?.$2.where((captain) => captain.id == _captainId).firstOrNull;
        final title = normalizeListingText(_title.text);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FormSection(
              title: l10n.tabReviewPublish,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    check(l10n.listingTitleLabel, title.isNotEmpty, title.isEmpty ? null : title),
                    check(l10n.tripTypeLabel, _category != null, _category?.label(l10n)),
                    check(l10n.priceFieldLabel, validatePrice(_price.text) == null),
                    check(l10n.capacityFieldLabel, validateCapacity(_capacity.text) == null),
                    check(l10n.marinaLabel, _marinaId != null),
                    check(l10n.scheduleLabel, validateSchedule(_start, _end) == null),
                    check(l10n.boatLabel, boat?.status == BoatStatus.verified,
                        boat == null ? l10n.notChosen : '${boat.name} · ${boat.status.label(l10n)}'),
                    check(l10n.captainLabel, captain?.status == DocumentState.verified,
                        captain == null ? l10n.notChosen : '${captain.fullName} · ${captain.status.label(l10n)}'),
                    check(l10n.tabAmenities, true,
                        _amenities.isEmpty ? l10n.noAmenities : l10n.amenitiesCount(_amenities.length)),
                  ],
                ),
                Text(l10n.publishHint, style: textTheme.bodySmall?.copyWith(color: AppColors.muted)),
              ],
            ),
            if (blockers.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              PublishBlockers(blockers: blockers, onOpenVerification: _busy ? null : _openVerification),
            ],
          ],
        );
      },
    );
  }

  /// The registered marinas from the server; a listing cannot name any other marina.
  Widget _marinaField(AppLocalizations l10n) {
    return FutureBuilder<List<RegisteredMarina>>(
      future: _marinas,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Row(
            children: [
              Expanded(child: FormErrorText(message: l10n.marinasLoadFailed)),
              TextButton(
                onPressed: _busy ? null : () => setState(() {
                  _marinas = _loadMarinas();
                }),
                child: Text(l10n.retry),
              ),
            ],
          );
        }
        final marinas = snapshot.data;
        return DropdownButtonFormField<int>(
          // Rebuilt once the marinas arrive, so the listing's current marina is selected.
          key: ValueKey(marinas == null),
          initialValue: marinas != null && marinas.any((marina) => marina.id == _marinaId) ? _marinaId : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.marinaLabel,
            helperText: l10n.marinaHelper,
            helperMaxLines: 3,
            prefixIcon: const Icon(Icons.place_outlined),
          ),
          items: [
            for (final marina in marinas ?? const <RegisteredMarina>[])
              DropdownMenuItem(
                value: marina.id,
                child: Text(marina.localizedName(l10n.localeName), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _busy || marinas == null ? null : (value) => setState(() => _marinaId = value),
          validator: (value) => value == null ? l10n.errorRequired : null,
        );
      },
    );
  }

  Widget _marinaAndScheduleSection(AppLocalizations l10n) {
    final scheduleError = _submitted ? validateSchedule(_start, _end) : null;
    final start = _start;
    final end = _end;
    return _FormSection(
      title: l10n.sectionMarinaSchedule,
      children: [
        _marinaField(l10n),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.sm,
          children: [
            _TimeButton(
              label: l10n.departureTimeLabel,
              value: start,
              icon: Icons.login,
              onPressed: _busy ? null : () => _pickTime(start: true),
            ),
            _TimeButton(
              label: l10n.returnTimeLabel,
              value: end,
              icon: Icons.logout,
              onPressed: _busy ? null : () => _pickTime(start: false),
            ),
          ],
        ),
        if (scheduleError != null)
          FormErrorText(message: listingInputErrorText(scheduleError, l10n))
        else if (start != null && end != null && validateSchedule(start, end) == null)
          Text('${l10n.durationLabel}: ${formatDuration(l10n, minutesBetween(start, end))}'),
        Text(l10n.scheduleHelper, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
      ],
    );
  }

  Widget _coverSection(AppLocalizations l10n) {
    return _FormSection(
      title: l10n.sectionCoverPhoto,
      children: [
        Text(l10n.coverPhotoNote, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _CoverOption(
              label: l10n.noCoverPhoto,
              selected: _cover == null,
              onTap: _busy ? null : () => setState(() => _cover = null),
              child: const TripImagePlaceholder(),
            ),
            for (final (index, image) in coverImageChoices.indexed)
              _CoverOption(
                label: l10n.coverPhotoNumber(index + 1),
                selected: _cover == image,
                onTap: _busy ? null : () => setState(() => _cover = image),
                child: TripImage(assetPath: 'assets/images/$image'),
              ),
          ],
        ),
      ],
    );
  }
}

/// Why a listing cannot be published yet, each reason in words, with the way to fix verification problems.
class PublishBlockers extends StatelessWidget {
  const PublishBlockers({super.key, required this.blockers, required this.onOpenVerification});

  final List<PublishBlocker> blockers;
  final VoidCallback? onOpenVerification;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.blockersTitle, style: textTheme.titleSmall),
            for (final blocker in blockers)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline, size: 18, color: AppColors.gold),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text(blocker.label(l10n))),
                  ],
                ),
              ),
            if (blockers.any((blocker) => blocker.needsVerification)) ...[
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.tonalIcon(
                  onPressed: onOpenVerification,
                  icon: const Icon(Icons.verified_user_outlined),
                  label: Text(l10n.openVerification),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            for (final child in children) ...[const SizedBox(height: AppSpacing.md), child],
          ],
        ),
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({required this.label, required this.value, required this.icon, required this.onPressed});

  final String label;
  final TimeOfDay? value;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final time = value;
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(minimumSize: const Size(160, 48)),
      icon: Icon(icon),
      label: Text('$label: ${time == null ? l10n.chooseTime : formatTime(time, l10n)}'),
    );
  }
}

class _CoverOption extends StatelessWidget {
  const _CoverOption({required this.label, required this.selected, required this.onTap, required this.child});

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 96,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? AppColors.ocean : AppColors.outline, width: selected ? 3 : 1),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                child,
                if (selected)
                  const Align(
                    alignment: AlignmentDirectional.topEnd,
                    child: Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(Icons.check_circle, color: Colors.white, size: 20),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
