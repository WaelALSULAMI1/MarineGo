import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/formatters.dart';
import '../l10n/listing_messages.dart';
import '../models/owner_listing.dart';
import '../models/user_profile.dart';
import '../models/trip.dart';
import '../services/auth_controller.dart';
import '../services/listing_validators.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_fields.dart';
import '../widgets/centered_content.dart';
import '../widgets/language_button.dart';
import '../widgets/notice_banner.dart';
import '../widgets/role_gate.dart';
import '../widgets/trip_image.dart';

/// Creates a new draft, or edits [existing]. Returns the saved listing to the previous screen.
class ListingFormScreen extends StatefulWidget {
  const ListingFormScreen({super.key, required this.auth, required this.onToggleLanguage, this.existing});

  final AuthController auth;
  final VoidCallback onToggleLanguage;
  final OwnerListing? existing;

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final OwnerListing? _existing = widget.existing;
  late final _title = TextEditingController(text: _existing?.title);
  late final _titleEn = TextEditingController(text: _existing?.titleEn);
  late final _description = TextEditingController(text: _existing?.description);
  late final _descriptionEn = TextEditingController(text: _existing?.descriptionEn);
  late final _boatDetails = TextEditingController(text: _existing?.boatDetails);
  late final _price = TextEditingController(text: _existing == null ? null : formatApiPrice(_existing.price));
  late final _capacity = TextEditingController(text: _existing?.capacity.toString());
  late int? _marinaId = _existing?.marinaId;
  late Future<List<RegisteredMarina>> _marinas = _loadMarinas();
  late TripCategory? _category = _existing?.category;
  late BookingType _bookingType = _existing?.bookingType ?? BookingType.shared;
  late TimeOfDay? _start = _existing?.startTime;
  late TimeOfDay? _end = _existing?.endTime;
  late String? _cover = _existing?.coverImage;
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

  @override
  void dispose() {
    for (final controller in [_title, _titleEn, _description, _descriptionEn, _boatDetails, _price, _capacity]) {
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

  Future<void> _save() async {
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
      return;
    }
    final draft = ListingDraft(
      title: normalizeListingText(_title.text),
      titleEn: _optional(_titleEn),
      description: normalizeListingText(_description.text, multiline: true),
      descriptionEn: _optional(_descriptionEn, multiline: true),
      boatDetails: _optional(_boatDetails, multiline: true),
      category: _category!,
      bookingType: _bookingType,
      price: normalizeNumber(_price.text),
      capacity: int.parse(normalizeNumber(_capacity.text)),
      marinaId: marinaId,
      startTime: _start!,
      endTime: _end!,
      coverImage: _cover,
    );
    setState(() => _busy = true);
    try {
      final existing = _existing;
      final saved = await widget.auth.authorized(
        (api, idToken) => existing == null
            ? api.createListing(idToken, draft)
            : api.updateListing(idToken, existing.id, draft),
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.listingSaved)));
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? l10n.createListingTitle : l10n.editListingTitle),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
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
                        NoticeBanner(message: l10n.draftSaveNote),
                        const SizedBox(height: AppSpacing.md),
                        _basicsSection(l10n),
                        const SizedBox(height: AppSpacing.md),
                        _boatAndPriceSection(l10n),
                        const SizedBox(height: AppSpacing.md),
                        _marinaAndScheduleSection(l10n),
                        const SizedBox(height: AppSpacing.md),
                        _coverSection(l10n),
                        const SizedBox(height: AppSpacing.lg),
                        if (_failure != null) ...[
                          FormErrorText(message: _failure!),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        SubmitButton(
                          label: _existing == null ? l10n.saveDraft : l10n.saveChanges,
                          busy: _busy,
                          onPressed: _save,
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
    String? Function(String?) title({bool optional = false}) => listingValidator(
          (value) => validateListingText(value, min: ListingLimits.titleMin, max: ListingLimits.titleMax,
              optional: optional),
          l10n,
          min: ListingLimits.titleMin,
          max: ListingLimits.titleMax,
        );
    String? Function(String?) description({bool optional = false}) => listingValidator(
          (value) => validateListingText(value, min: ListingLimits.descriptionMin, max: ListingLimits.descriptionMax,
              optional: optional, multiline: true),
          l10n,
          min: ListingLimits.descriptionMin,
          max: ListingLimits.descriptionMax,
        );
    return _FormSection(
      title: l10n.sectionBasics,
      children: [
        _text(_title, label: l10n.listingTitleLabel, icon: Icons.title, validator: title()),
        _text(_titleEn, label: l10n.titleEnLabel, direction: TextDirection.ltr, validator: title(optional: true)),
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
        _text(
          _descriptionEn,
          label: l10n.descriptionEnLabel,
          multiline: true,
          direction: TextDirection.ltr,
          validator: description(optional: true),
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
