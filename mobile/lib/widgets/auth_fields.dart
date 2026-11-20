import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/auth_messages.dart';
import '../models/user_profile.dart';
import '../services/validators.dart';
import '../theme/app_theme.dart';
import 'notice_banner.dart';

class EmailField extends StatelessWidget {
  const EmailField({super.key, required this.controller, required this.enabled, required this.autovalidateMode});

  final TextEditingController controller;
  final bool enabled;
  final AutovalidateMode autovalidateMode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      enabled: enabled,
      autovalidateMode: autovalidateMode,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.next,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(labelText: l10n.emailLabel, prefixIcon: const Icon(Icons.email_outlined)),
      validator: localizedValidator(validateEmail, l10n),
    );
  }
}

class FullNameField extends StatelessWidget {
  const FullNameField({super.key, required this.controller, required this.enabled, required this.autovalidateMode});

  final TextEditingController controller;
  final bool enabled;
  final AutovalidateMode autovalidateMode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      enabled: enabled,
      autovalidateMode: autovalidateMode,
      autofillHints: const [AutofillHints.name],
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: l10n.fullNameLabel, prefixIcon: const Icon(Icons.person_outline)),
      validator: localizedValidator(validateFullName, l10n),
    );
  }
}

/// Customer or boat owner, plus the business name that only boat owners have.
/// Administrator is not offered: that role is only granted on the server with `python -m app.grant_admin`.
class AccountTypeFields extends StatelessWidget {
  const AccountTypeFields({
    super.key,
    required this.role,
    required this.onRoleChanged,
    required this.businessName,
    required this.enabled,
    required this.autovalidateMode,
  });

  final UserRole role;
  final ValueChanged<UserRole> onRoleChanged;
  final TextEditingController businessName;
  final bool enabled;
  final AutovalidateMode autovalidateMode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.accountTypeLabel, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<UserRole>(
          segments: [
            for (final option in [UserRole.customer, UserRole.boatOwner])
              ButtonSegment(value: option, label: Text(roleLabel(option, l10n))),
          ],
          selected: {role},
          onSelectionChanged: enabled ? (selection) => onRoleChanged(selection.single) : null,
        ),
        if (role == UserRole.boatOwner) ...[
          const SizedBox(height: AppSpacing.md),
          NoticeBanner(message: l10n.boatOwnerSetupHint),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: businessName,
            enabled: enabled,
            autovalidateMode: autovalidateMode,
            autofillHints: const [AutofillHints.organizationName],
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: l10n.businessNameLabel,
              prefixIcon: const Icon(Icons.storefront_outlined),
            ),
            validator: localizedValidator(validateBusinessName, l10n),
          ),
        ],
      ],
    );
  }
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.validator,
    required this.enabled,
    required this.autovalidateMode,
    this.isNewPassword = false,
    this.helperText,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?) validator;
  final bool enabled;
  final AutovalidateMode autovalidateMode;
  final bool isNewPassword;
  final String? helperText;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      autovalidateMode: widget.autovalidateMode,
      obscureText: _obscured,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: [widget.isNewPassword ? AutofillHints.newPassword : AutofillHints.password],
      textInputAction: widget.onSubmitted == null ? TextInputAction.next : TextInputAction.done,
      onFieldSubmitted: widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helperText,
        helperMaxLines: 2,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _obscured ? l10n.showPassword : l10n.hidePassword,
          icon: Icon(_obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _obscured = !_obscured),
        ),
      ),
      validator: widget.validator,
    );
  }
}

class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.label, required this.busy, required this.onPressed});

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
          : Text(label),
    );
  }
}

class FormErrorText extends StatelessWidget {
  const FormErrorText({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(message, style: const TextStyle(color: AppColors.error))),
        ],
      ),
    );
  }
}
