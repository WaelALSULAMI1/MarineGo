import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/auth_messages.dart';
import '../l10n/booking_messages.dart';
import '../models/passenger.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../services/validators.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/auth_fields.dart';
import '../widgets/booking_widgets.dart';
import '../widgets/language_button.dart';
import '../widgets/role_gate.dart';
import '../widgets/status_message.dart';

/// Server messages the screen tells apart (backend/app/routers/bookings.py).
const outdatedListDetail = 'The passenger details were changed elsewhere. Reload them and try again.';
const duplicateIdDetail = 'Each passenger needs a different ID number';

/// The passenger details of one of the customer's bookings.
///
/// A shared booking shows one numbered form per reserved seat ("Your details" for a single seat). A full charter
/// shows a group form: passengers are added one by one up to the party size, and any can be removed. Either list
/// can be saved partly filled and completed later. Leaving with unsaved changes asks first.
class PassengerDetailsScreen extends StatefulWidget {
  const PassengerDetailsScreen({
    super.key,
    required this.auth,
    required this.onToggleLanguage,
    required this.bookingId,
  });

  final AuthController auth;
  final VoidCallback onToggleLanguage;
  final int bookingId;

  @override
  State<PassengerDetailsScreen> createState() => _PassengerDetailsScreenState();
}

/// One passenger form. [id] is the saved passenger it edits, or null for a new one.
class _Entry {
  _Entry({this.id, String name = '', String idNumber = ''})
      : name = TextEditingController(text: name),
        idNumber = TextEditingController(text: idNumber);

  final int? id;
  final TextEditingController name;
  final TextEditingController idNumber;

  /// A form left completely empty is not a passenger; it is skipped when saving.
  bool get isBlank => name.text.trim().isEmpty && idNumber.text.trim().isEmpty;

  void dispose() {
    name.dispose();
    idNumber.dispose();
  }
}

class _PassengerDetailsScreenState extends State<PassengerDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  BookingPassengers? _data;
  Object? _loadError;
  List<_Entry> _entries = [];
  bool _dirty = false;
  bool _saving = false;
  bool _submitted = false;
  String? _failure;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      entry.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final data = await widget.auth.authorized((api, idToken) => api.fetchPassengers(idToken, widget.bookingId));
      if (mounted) {
        setState(() => _apply(data));
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _loadError = error);
      }
    }
  }

  /// Shows [data] as saved on the server, replacing any edits.
  void _apply(BookingPassengers data) {
    for (final entry in _entries) {
      entry.dispose();
    }
    final saved = [
      for (final passenger in data.passengers)
        _Entry(id: passenger.id, name: passenger.fullName, idNumber: passenger.idNumber),
    ];
    final slots = !data.canEdit
        ? 0
        : data.bookingType == BookingType.shared
            ? data.seatCount - saved.length
            : (saved.isEmpty ? 1 : 0);
    _data = data;
    _entries = [...saved, for (var index = 0; index < slots; index++) _Entry()];
    _dirty = false;
    _submitted = false;
  }

  /// Rebuilds on every edit, so the unsaved-changes label and the clear buttons follow what is typed.
  void _changed() => setState(() => _dirty = true);

  void _addEntry() {
    setState(() {
      _entries = [..._entries, _Entry()];
      _dirty = true;
    });
  }

  /// Charter: removes the form. Shared: empties it, as the seat stays booked.
  void _removeEntry(int index, {required bool keepSlot}) {
    setState(() {
      final entry = _entries[index];
      if (keepSlot) {
        _entries[index] = _Entry();
      } else {
        _entries = [..._entries]..removeAt(index);
      }
      entry.dispose();
      _dirty = true;
    });
  }

  Future<void> _save() async {
    final data = _data;
    final l10n = AppLocalizations.of(context);
    if (data == null || _saving) {
      return;
    }
    setState(() {
      _submitted = true;
      _failure = null;
      _notice = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() => _failure = l10n.passengersCheckDetails);
      return;
    }
    final drafts = [
      for (final entry in _entries)
        if (!entry.isBlank)
          PassengerDraft(
            id: entry.id,
            fullName: normalizeName(entry.name.text),
            idNumber: normalizeIdNumber(entry.idNumber.text),
          ),
    ];
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final saved = await widget.auth.authorized(
        (api, idToken) => api.savePassengers(
          idToken,
          widget.bookingId,
          expectedVersion: data.version,
          passengers: drafts,
        ),
      );
      if (!mounted) {
        return;
      }
      setState(() => _apply(saved));
      messenger.showSnackBar(SnackBar(content: Text(l10n.passengersSaved)));
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.statusCode == 409) {
        // Either another device saved first, or the booking was cancelled or has departed meanwhile.
        final outdated = error.detail == outdatedListDetail;
        await _load();
        if (mounted) {
          setState(() => outdated ? _notice = l10n.passengersOutdated : _failure = l10n.passengersLocked);
        }
      } else {
        setState(() => _failure = switch (error.statusCode) {
              422 when error.detail == duplicateIdDetail => l10n.errorDuplicateIdNumber,
              422 => l10n.passengersCheckDetails,
              _ => l10n.passengersSaveFailed,
            });
      }
    } on Exception {
      if (mounted) {
        setState(() => _failure = l10n.passengersSaveFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _confirmLeave() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.discardChangesTitle, textAlign: TextAlign.center),
        content: Text(l10n.discardChangesBody, textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
            child: Text(l10n.keepEditing),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: const Size(96, 48)),
            child: Text(l10n.discardChanges),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _confirmLeave();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.passengerDetailsTitle, overflow: TextOverflow.ellipsis),
          actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
        ),
        body: RoleGate(
          auth: widget.auth,
          role: UserRole.customer,
          builder: (context) => ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            children: [
              BookingPage(
                child: data != null
                    ? _content(data, l10n)
                    : _loadError == null
                        ? StatusMessage.loading(message: l10n.loadingPassengers)
                        : StatusMessage(
                            icon: Icons.cloud_off_outlined,
                            title: l10n.passengersLoadFailed,
                            actionLabel: l10n.retry,
                            onAction: _load,
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BookingPassengers data, AppLocalizations l10n) {
    final shared = data.bookingType == BookingType.shared;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Summary(data: data, dirty: _dirty),
        const SizedBox(height: AppSpacing.md),
        if (_notice != null) ...[
          Semantics(
            liveRegion: true,
            child: InfoNote(
              message: _notice!,
              icon: Icons.sync_problem_outlined,
              color: AppColors.gold,
              background: AppColors.goldSoft,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (!data.canEdit)
          ..._readOnly(data, l10n)
        else ...[
          InfoNote(
            message: l10n.demoIdNotice,
            icon: Icons.badge_outlined,
            color: AppColors.gold,
            background: AppColors.goldSoft,
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            icon: shared ? Icons.event_seat_outlined : Icons.groups_outlined,
            title: shared
                ? (data.seatCount == 1 ? l10n.yourDetailsTitle : l10n.passengerDetailsTitle)
                : l10n.groupPassengersTitle,
            subtitle: shared ? l10n.sharedPassengersIntro(data.seatCount) : l10n.charterPassengersIntro(data.seatCount),
          ),
          const SizedBox(height: AppSpacing.md),
          Form(
            key: _formKey,
            autovalidateMode: _submitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < _entries.length; index++) ...[
                  _PassengerForm(
                    key: ObjectKey(_entries[index]),
                    entry: _entries[index],
                    title: shared && data.seatCount == 1 ? null : l10n.passengerNumber(index + 1),
                    enabled: !_saving,
                    removeLabel: shared ? l10n.clearPassenger(index + 1) : l10n.removePassenger(index + 1),
                    removeIcon: shared ? Icons.backspace_outlined : Icons.delete_outline,
                    onRemove: _saving || (shared && _entries[index].isBlank)
                        ? null
                        : () => _removeEntry(index, keepSlot: shared),
                    onChanged: _changed,
                    duplicateOf: (value) => _isDuplicate(index, value),
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                ],
              ],
            ),
          ),
          if (!shared && _entries.length < data.seatCount)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _addEntry,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: Text(l10n.addPassenger),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          InfoNote(message: l10n.passengerPrivacyNote, icon: Icons.lock_outline),
          if (_failure != null) ...[
            const SizedBox(height: AppSpacing.md),
            FormErrorText(message: _failure!),
          ],
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(l10n.savePassengers),
          ),
        ],
      ],
    );
  }

  List<Widget> _readOnly(BookingPassengers data, AppLocalizations l10n) {
    if (_failure != null) {
      return [
        FormErrorText(message: _failure!),
        const SizedBox(height: AppSpacing.md),
        ..._savedList(data, l10n),
      ];
    }
    return [
      InfoNote(message: l10n.passengersLocked, icon: Icons.lock_outline, color: AppColors.muted, background: AppColors.surfaceMuted),
      const SizedBox(height: AppSpacing.md),
      ..._savedList(data, l10n),
    ];
  }

  List<Widget> _savedList(BookingPassengers data, AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    if (data.passengers.isEmpty) {
      return [Text(l10n.noPassengersAdded, style: textTheme.bodyLarge?.copyWith(color: AppColors.muted))];
    }
    return [
      AdminSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, passenger) in data.passengers.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppColors.tealSoft,
                  foregroundColor: AppColors.teal,
                  child: Text('${index + 1}'),
                ),
                title: Text(passenger.fullName, style: textTheme.titleMedium?.copyWith(color: AppColors.ink)),
                subtitle: Text(passenger.idNumber, textDirection: TextDirection.ltr),
              ),
          ],
        ),
      ),
    ];
  }

  bool _isDuplicate(int index, String value) {
    final id = normalizeIdNumber(value);
    return id.isNotEmpty &&
        _entries.indexed.any((other) => other.$1 != index && normalizeIdNumber(other.$2.idNumber.text) == id);
  }
}

/// Which booking the list belongs to and how complete it is, as saved on the server.
class _Summary extends StatelessWidget {
  const _Summary({required this.data, required this.dirty});

  final BookingPassengers data;
  final bool dirty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final progressColor = data.complete ? AppColors.success : AppColors.teal;
    return AdminSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              BookingStatusPill(status: data.status),
              Text(l10n.bookingNumber(data.bookingId), style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
              if (dirty)
                StatusPill(label: l10n.unsavedChanges, icon: Icons.edit_note, color: AppColors.gold),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            data.localizedTitle(l10n.localeName),
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            [
              data.bookingType.label(l10n),
              '${formatSaudiDay(data.departureAt, l10n)} · ${formatSaudiTime(data.departureAt, l10n)}',
              l10n.passengers(data.seatCount),
            ].join(' · '),
            style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.passengersProgress(data.submitted, data.seatCount),
                  style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
                const SizedBox(height: AppSpacing.sm),
                ProgressTrack(value: data.seatCount == 0 ? 0 : data.submitted / data.seatCount, color: progressColor),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Icon(
                      data.complete ? Icons.check_circle_outline : Icons.pending_outlined,
                      size: 18,
                      color: data.complete ? AppColors.success : AppColors.gold,
                    ),
                    const SizedBox(width: AppSpacing.xs + 2),
                    Expanded(
                      child: Text(
                        l10n.passengersRemaining(data.remaining),
                        style: textTheme.bodyMedium?.copyWith(color: AppColors.ink),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Name and demo ID of one passenger. Both are required once either is filled in.
class _PassengerForm extends StatelessWidget {
  const _PassengerForm({
    super.key,
    required this.entry,
    required this.title,
    required this.enabled,
    required this.removeLabel,
    required this.removeIcon,
    required this.onRemove,
    required this.onChanged,
    required this.duplicateOf,
  });

  final _Entry entry;
  final String? title;
  final bool enabled;
  final String removeLabel;
  final IconData removeIcon;
  final VoidCallback? onRemove;
  final VoidCallback onChanged;
  final bool Function(String value) duplicateOf;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AdminSurface(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: title == null
                    ? const SizedBox.shrink()
                    : Semantics(
                        header: true,
                        child: Text(
                          title!,
                          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                        ),
                      ),
              ),
              IconButton(
                tooltip: removeLabel,
                constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                onPressed: onRemove,
                icon: Icon(removeIcon),
              ),
            ],
          ),
          TextFormField(
            controller: entry.name,
            enabled: enabled,
            maxLength: maxNameLength,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: InputDecoration(
              labelText: l10n.passengerNameLabel,
              prefixIcon: const Icon(Icons.person_outline),
              counterText: '',
            ),
            onChanged: (_) => onChanged(),
            validator: (value) {
              if (entry.isBlank) {
                return null;
              }
              final error = validateFullName(value);
              return error == null ? null : inputErrorText(error, l10n);
            },
          ),
          const SizedBox(height: AppSpacing.md - 4),
          TextFormField(
            controller: entry.idNumber,
            enabled: enabled,
            maxLength: maxIdNumberLength + 10,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9 ]'))],
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: l10n.demoIdLabel,
              hintText: l10n.demoIdHint,
              hintTextDirection: TextDirection.ltr,
              prefixIcon: const Icon(Icons.badge_outlined),
              counterText: '',
            ),
            onChanged: (_) => onChanged(),
            validator: (value) {
              if (entry.isBlank) {
                return null;
              }
              final error = validateDemoIdNumber(value);
              if (error != null) {
                return inputErrorText(error, l10n);
              }
              return duplicateOf(value ?? '') ? l10n.errorDuplicateIdNumber : null;
            },
          ),
        ],
      ),
    );
  }
}
