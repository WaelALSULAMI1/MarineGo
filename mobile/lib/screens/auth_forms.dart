import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/auth_messages.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import '../services/auth_service.dart';
import '../services/demo_accounts.dart';
import '../services/validators.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/auth_fields.dart';

class SignInForm extends StatefulWidget {
  const SignInForm({
    super.key,
    required this.auth,
    required this.onCreateAccount,
    this.quickAccounts = demoAccounts,
  });

  final AuthController auth;
  final VoidCallback onCreateAccount;

  /// Accounts offered as one-tap sign-in; empty except in a local demonstration.
  final List<DemoAccount> quickAccounts;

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
    await _signIn(_email.text, _password.text);
  }

  Future<void> _signInAs(DemoAccount account) async {
    setState(() => _failure = null);
    await _signIn(account.email, account.password);
  }

  Future<void> _signIn(String email, String password) async {
    final failure = await widget.auth.signIn(email, password);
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
    final quickAccounts = widget.quickAccounts.where((account) => account.isConfigured);
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: _FormLayout(
          title: l10n.signInTitle,
          children: [
            if (widget.auth.sessionExpired) InfoNote(message: l10n.sessionExpiredNotice, icon: Icons.lock_clock_outlined),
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
            if (quickAccounts.isNotEmpty) ...[
              const Divider(),
              Text(l10n.demoSignInTitle, style: Theme.of(context).textTheme.titleSmall),
              for (final account in quickAccounts)
                OutlinedButton.icon(
                  onPressed: busy ? null : () => _signInAs(account),
                  icon: Icon(switch (account.role) {
                    UserRole.customer => Icons.person_outline,
                    UserRole.boatOwner => Icons.directions_boat_outlined,
                    UserRole.administrator => Icons.fact_check_outlined,
                  }),
                  label: Text(roleLabel(account.role, l10n)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Sign-up collects the account and the profile in one step, so nothing has to be typed twice.
class RegisterForm extends StatefulWidget {
  const RegisterForm({super.key, required this.auth, required this.onSignIn});

  final AuthController auth;
  final VoidCallback onSignIn;

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _businessName = TextEditingController();
  UserRole _role = UserRole.customer;
  AutovalidateMode _validation = AutovalidateMode.disabled;
  AuthFailure? _failure;

  @override
  void dispose() {
    for (final controller in [_fullName, _email, _password, _confirmation, _businessName]) {
      controller.dispose();
    }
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
    final failure = await widget.auth.register(
      email: _email.text,
      password: _password.text,
      profile: _profileDraft(fullName: _fullName.text, role: _role, businessName: _businessName.text),
    );
    if (!mounted || failure == null) {
      return;
    }
    if (failure == AuthFailure.sessionExpired) {
      widget.onSignIn(); // The account exists now; the sign-in form explains that a new sign-in is needed.
      return;
    }
    setState(() => _failure = failure);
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
            FullNameField(controller: _fullName, enabled: !busy, autovalidateMode: _validation),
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
            ),
            AccountTypeFields(
              role: _role,
              onRoleChanged: (role) => setState(() => _role = role),
              businessName: _businessName,
              enabled: !busy,
              autovalidateMode: _validation,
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

/// Shown when the Firebase account exists but the MarineGo profile does not: the profile could not be
/// saved during sign-up (its details are shown again for a retry), or the account was created elsewhere.
class ProfileSetupForm extends StatefulWidget {
  const ProfileSetupForm({super.key, required this.auth});

  final AuthController auth;

  @override
  State<ProfileSetupForm> createState() => _ProfileSetupFormState();
}

class _ProfileSetupFormState extends State<ProfileSetupForm> {
  final _formKey = GlobalKey<FormState>();
  late final PendingProfile? _pending = widget.auth.pendingProfile;
  late final _fullName = TextEditingController(text: _pending?.draft.fullName);
  late final _businessName = TextEditingController(text: _pending?.draft.businessName);
  late UserRole _role = _pending?.draft.role ?? UserRole.customer;
  late AuthFailure? _failure = _pending?.failure;
  AutovalidateMode _validation = AutovalidateMode.disabled;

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
      _profileDraft(fullName: _fullName.text, role: _role, businessName: _businessName.text),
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
          if (_pending == null)
            Text(l10n.profileSetupHint, style: const TextStyle(color: AppColors.muted))
          else
            InfoNote(message: l10n.profileSaveFailedNotice, icon: Icons.error_outline, color: AppColors.error),
          FullNameField(controller: _fullName, enabled: !busy, autovalidateMode: _validation),
          AccountTypeFields(
            role: _role,
            onRoleChanged: (role) => setState(() => _role = role),
            businessName: _businessName,
            enabled: !busy,
            autovalidateMode: _validation,
          ),
          if (_failure != null) FormErrorText(message: authFailureText(_failure!, l10n)),
          SubmitButton(label: l10n.saveProfile, busy: busy, onPressed: _submit),
          TextButton(onPressed: busy ? null : widget.auth.signOut, child: Text(l10n.useAnotherAccount)),
        ],
      ),
    );
  }
}

/// Cleans the typed values the same way the server does, so what is validated is what is sent.
ProfileDraft _profileDraft({required String fullName, required UserRole role, required String businessName}) {
  return ProfileDraft(
    fullName: normalizeName(fullName),
    role: role,
    businessName: role == UserRole.boatOwner ? normalizeName(businessName) : null,
  );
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
