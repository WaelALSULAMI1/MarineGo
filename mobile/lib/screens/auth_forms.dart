import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/auth_messages.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import '../services/auth_service.dart';
import '../services/validators.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_fields.dart';
import '../widgets/notice_banner.dart';

class SignInForm extends StatefulWidget {
  const SignInForm({super.key, required this.auth, required this.onCreateAccount});

  final AuthController auth;
  final VoidCallback onCreateAccount;

  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  AutovalidateMode _validation = AutovalidateMode.disabled;
  AuthFailure? _failure;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _failure = null;
      _validation = AutovalidateMode.always;
    });
    if (widget.auth.isBusy || !_formKey.currentState!.validate()) {
      return;
    }
    final failure = await widget.auth.signIn(_email.text, _password.text);
    if (mounted && failure != null) {
      setState(() {
        _failure = failure;
        if (failure == AuthFailure.invalidCredentials) {
          _password.clear();
          _validation = AutovalidateMode.disabled;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = widget.auth.isBusy;
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: _FormLayout(
          title: l10n.signInTitle,
          children: [
            if (widget.auth.sessionExpired) NoticeBanner(message: l10n.sessionExpiredNotice),
            EmailField(controller: _email, enabled: !busy, autovalidateMode: _validation),
            PasswordField(
              controller: _password,
              autovalidateMode: _validation,
              label: l10n.passwordLabel,
              validator: localizedValidator(validateSignInPassword, l10n),
              enabled: !busy,
              onSubmitted: _submit,
            ),
            if (_failure != null) FormErrorText(message: authFailureText(_failure!, l10n)),
            SubmitButton(label: l10n.signIn, busy: busy, onPressed: _submit),
            TextButton(onPressed: busy ? null : widget.onCreateAccount, child: Text(l10n.noAccountPrompt)),
          ],
        ),
      ),
    );
  }
}

class RegisterForm extends StatefulWidget {
  const RegisterForm({super.key, required this.auth, required this.onSignIn});

  final AuthController auth;
  final VoidCallback onSignIn;

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  AutovalidateMode _validation = AutovalidateMode.disabled;
  AuthFailure? _failure;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _failure = null;
      _validation = AutovalidateMode.always;
    });
    if (widget.auth.isBusy || !_formKey.currentState!.validate()) {
      return;
    }
    final failure = await widget.auth.register(_email.text, _password.text);
    if (mounted && failure != null) {
      setState(() => _failure = failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = widget.auth.isBusy;
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: _FormLayout(
          title: l10n.createAccountTitle,
          children: [
            EmailField(controller: _email, enabled: !busy, autovalidateMode: _validation),
            PasswordField(
              controller: _password,
              autovalidateMode: _validation,
              label: l10n.passwordLabel,
              helperText: l10n.passwordPolicyHint(PasswordPolicy.minLength),
              validator: localizedValidator(validateNewPassword, l10n),
              enabled: !busy,
              isNewPassword: true,
            ),
            PasswordField(
              controller: _confirmation,
              autovalidateMode: _validation,
              label: l10n.confirmPasswordLabel,
              validator: localizedValidator((value) => validatePasswordConfirmation(_password.text, value), l10n),
              enabled: !busy,
              isNewPassword: true,
              onSubmitted: _submit,
            ),
            if (_failure != null) FormErrorText(message: authFailureText(_failure!, l10n)),
            SubmitButton(label: l10n.createAccount, busy: busy, onPressed: _submit),
            TextButton(onPressed: busy ? null : widget.onSignIn, child: Text(l10n.haveAccountPrompt)),
          ],
        ),
      ),
    );
  }
}

/// Shown after sign-up (or when an account has no profile yet). Administrator is not offered:
/// that role is only granted on the server with `python -m app.grant_admin`.
class ProfileSetupForm extends StatefulWidget {
  const ProfileSetupForm({super.key, required this.auth});

  final AuthController auth;

  @override
  State<ProfileSetupForm> createState() => _ProfileSetupFormState();
}

class _ProfileSetupFormState extends State<ProfileSetupForm> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _businessName = TextEditingController();
  UserRole _role = UserRole.customer;
  AutovalidateMode _validation = AutovalidateMode.disabled;
  AuthFailure? _failure;

  @override
  void dispose() {
    _fullName.dispose();
    _businessName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _failure = null;
      _validation = AutovalidateMode.always;
    });
    if (widget.auth.isBusy || !_formKey.currentState!.validate()) {
      return;
    }
    final failure = await widget.auth.createProfile(
      fullName: _fullName.text,
      role: _role,
      businessName: _businessName.text,
    );
    if (mounted && failure != null) {
      setState(() => _failure = failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = widget.auth.isBusy;
    return Form(
      key: _formKey,
      child: _FormLayout(
        title: l10n.profileSetupTitle,
        children: [
          Text(l10n.profileSetupHint, style: const TextStyle(color: AppColors.muted)),
          TextFormField(
            controller: _fullName,
            autovalidateMode: _validation,
            enabled: !busy,
            autofillHints: const [AutofillHints.name],
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: l10n.fullNameLabel, prefixIcon: const Icon(Icons.person_outline)),
            validator: localizedValidator(validateName, l10n),
          ),
          Text(l10n.accountTypeLabel, style: Theme.of(context).textTheme.titleSmall),
          SegmentedButton<UserRole>(
            segments: [
              for (final role in [UserRole.customer, UserRole.boatOwner])
                ButtonSegment(value: role, label: Text(roleLabel(role, l10n))),
            ],
            selected: {_role},
            onSelectionChanged: busy ? null : (selection) => setState(() => _role = selection.single),
          ),
          if (_role == UserRole.boatOwner) ...[
            NoticeBanner(message: l10n.boatOwnerSetupHint),
            TextFormField(
              controller: _businessName,
              autovalidateMode: _validation,
              enabled: !busy,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.businessNameLabel,
                prefixIcon: const Icon(Icons.storefront_outlined),
              ),
              validator: localizedValidator(validateName, l10n),
            ),
          ],
          if (_failure != null) FormErrorText(message: authFailureText(_failure!, l10n)),
          SubmitButton(label: l10n.saveProfile, busy: busy, onPressed: _submit),
          TextButton(onPressed: busy ? null : widget.auth.signOut, child: Text(l10n.useAnotherAccount)),
        ],
      ),
    );
  }
}

class _FormLayout extends StatelessWidget {
  const _FormLayout({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        for (final child in children) ...[const SizedBox(height: AppSpacing.md), child],
      ],
    );
  }
}
