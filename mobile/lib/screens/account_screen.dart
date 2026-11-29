import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/auth_messages.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_fields.dart';
import '../widgets/centered_content.dart';
import '../widgets/language_button.dart';
import '../widgets/notice_banner.dart';
import '../widgets/status_message.dart';
import 'auth_forms.dart';
import 'admin_dashboard_screen.dart';
import 'my_bookings_screen.dart';
import 'owner_dashboard_screen.dart';

/// Sign-in, sign-up, profile setup and the signed-in account, depending on the session state.
class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.auth,
    required this.onToggleLanguage,
    this.returnToCaller = false,
  });

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  /// Set when a guest was sent here to sign in before booking: a customer who signs in or finishes
  /// sign-up goes straight back to the trip instead of staying on the account page.
  final bool returnToCaller;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _showRegister = false;
  late bool _wasSignedIn = widget.auth.status == SessionStatus.signedIn;

  @override
  void initState() {
    super.initState();
    widget.auth.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    widget.auth.removeListener(_onSessionChanged);
    super.dispose();
  }

  /// A boat owner or administrator who signs in or finishes sign-up here continues to their dashboard.
  void _onSessionChanged() {
    final signedIn = widget.auth.status == SessionStatus.signedIn;
    final justSignedIn = signedIn && !_wasSignedIn;
    _wasSignedIn = signedIn;
    if (!justSignedIn || !mounted) {
      return;
    }
    if (widget.returnToCaller && widget.auth.profile?.role == UserRole.customer) {
      Navigator.of(context).pop();
      return;
    }
    final Widget? dashboard = switch (widget.auth.profile?.role) {
      UserRole.boatOwner => OwnerDashboardScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      UserRole.administrator => AdminDashboardScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      _ => null,
    };
    if (dashboard != null) {
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (context) => dashboard));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.account),
        actions: [LanguageButton(onPressed: widget.onToggleLanguage)],
      ),
      body: ListenableBuilder(
        listenable: widget.auth,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          children: [
            CenteredContent(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: _content(l10n),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(AppLocalizations l10n) {
    final auth = widget.auth;
    return switch (auth.status) {
      SessionStatus.notConfigured => StatusMessage(
          icon: Icons.lock_outline,
          title: l10n.authNotConfigured,
          message: l10n.authNotConfiguredHint,
        ),
      SessionStatus.loading => StatusMessage.loading(message: l10n.loadingAccount),
      SessionStatus.signedOut => _showRegister
          ? RegisterForm(auth: auth, onSignIn: () => setState(() => _showRegister = false))
          : SignInForm(auth: auth, onCreateAccount: () => setState(() => _showRegister = true)),
      SessionStatus.needsProfile => ProfileSetupForm(auth: auth),
      SessionStatus.profileUnavailable => StatusMessage(
          icon: Icons.cloud_off_outlined,
          title: l10n.profileLoadFailed,
          message: l10n.tripsLoadFailedHint,
          actionLabel: l10n.retry,
          onAction: auth.loadProfile,
        ),
      SessionStatus.signedIn => _ProfileView(
          auth: auth,
          profile: auth.profile!,
          onToggleLanguage: widget.onToggleLanguage,
          onSignOut: () {
            setState(() => _showRegister = false);
            auth.signOut();
          },
        ),
    };
  }
}

class _ProfileView extends StatefulWidget {
  const _ProfileView({
    required this.auth,
    required this.profile,
    required this.onSignOut,
    required this.onToggleLanguage,
  });

  final AuthController auth;
  final UserProfile profile;
  final VoidCallback onSignOut;
  final VoidCallback onToggleLanguage;

  @override
  State<_ProfileView> createState() => _ProfileViewState();
}

enum _VerificationNote { stillUnverified, emailSent }

class _ProfileViewState extends State<_ProfileView> {
  late final AppLifecycleListener _lifecycle;
  _VerificationNote? _note;
  AuthFailure? _failure;

  @override
  void initState() {
    super.initState();
    // The user usually opens the verification link in another tab or app, so the status is
    // checked again when this screen opens and when the app comes back to the foreground.
    // Nothing is polled in between.
    _lifecycle = AppLifecycleListener(onResume: _recheckQuietly);
    WidgetsBinding.instance.addPostFrameCallback((_) => _recheckQuietly());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _recheckQuietly() {
    if (mounted && !widget.profile.emailVerified && !widget.auth.isBusy) {
      unawaited(widget.auth.refreshEmailVerification()); // Errors are shown only for an explicit refresh.
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _note = null;
      _failure = null;
    });
    final failure = await widget.auth.refreshEmailVerification();
    if (!mounted) {
      return;
    }
    final profile = widget.auth.profile;
    setState(() {
      _failure = failure;
      if (failure == null && profile != null && !profile.emailVerified) {
        _note = _VerificationNote.stillUnverified;
      }
    });
  }

  Future<void> _resend() async {
    setState(() {
      _note = null;
      _failure = null;
    });
    final failure = await widget.auth.resendVerificationEmail();
    if (!mounted) {
      return;
    }
    setState(() {
      _failure = failure;
      if (failure == null) {
        _note = _VerificationNote.emailSent;
      }
    });
  }

  Widget _verificationActions(AppLocalizations l10n) {
    final auth = widget.auth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            FilledButton.tonalIcon(
              onPressed: auth.isBusy ? null : _refresh,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.refreshVerificationStatus),
            ),
            TextButton.icon(
              onPressed: auth.isBusy || !auth.canResendVerificationEmail ? null : _resend,
              icon: const Icon(Icons.outgoing_mail),
              label: Text(l10n.resendVerificationEmail),
            ),
          ],
        ),
        if (auth.isBusy) ...[
          const SizedBox(height: AppSpacing.sm),
          const LinearProgressIndicator(minHeight: 2),
        ],
        if (_failure != null) ...[
          const SizedBox(height: AppSpacing.sm),
          FormErrorText(message: authFailureText(_failure!, l10n)),
        ],
        if (_note != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            switch (_note!) {
              _VerificationNote.stillUnverified => l10n.emailStillNotVerified,
              _VerificationNote.emailSent => l10n.verificationEmailSent(widget.profile.email),
            },
            style: const TextStyle(color: AppColors.muted),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final auth = widget.auth;
    final profile = widget.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      child: Icon(Icons.person),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(profile.fullName, style: textTheme.titleMedium),
                          Text(profile.email, textDirection: TextDirection.ltr),
                        ],
                      ),
                    ),
                    Chip(label: Text(roleLabel(profile.role, l10n))),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Icon(
                      profile.emailVerified ? Icons.verified_outlined : Icons.mark_email_unread_outlined,
                      color: profile.emailVerified ? AppColors.mint : AppColors.gold,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text(profile.emailVerified ? l10n.emailVerified : l10n.emailNotVerified)),
                  ],
                ),
                if (!profile.emailVerified) _verificationActions(l10n),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        switch (profile.role) {
          UserRole.customer => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NoticeBanner(message: l10n.customerAreaHint),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (context) => MyBookingsScreen(auth: auth, onToggleLanguage: widget.onToggleLanguage),
                    ),
                  ),
                  icon: const Icon(Icons.confirmation_number_outlined),
                  label: Text(l10n.myBookings),
                ),
              ],
            ),
          UserRole.boatOwner => _OwnerSection(auth: auth, onToggleLanguage: widget.onToggleLanguage),
          UserRole.administrator => _AdminSection(auth: auth, onToggleLanguage: widget.onToggleLanguage),
        },
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          onPressed: auth.isBusy ? null : widget.onSignOut,
          icon: const Icon(Icons.logout),
          label: Text(l10n.signOut),
        ),
      ],
    );
  }
}

class _OwnerSection extends StatefulWidget {
  const _OwnerSection({required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<_OwnerSection> createState() => _OwnerSectionState();
}

class _OwnerSectionState extends State<_OwnerSection> {
  late Future<OwnerSummary> _summary = widget.auth.ownerSummary();

  Future<void> _openDashboard() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => OwnerDashboardScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
    if (mounted) {
      setState(() => _summary = widget.auth.ownerSummary());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SummaryCard<OwnerSummary>(
      title: l10n.ownerAreaTitle,
      future: _summary,
      action: FilledButton.icon(
        onPressed: _openDashboard,
        icon: const Icon(Icons.dashboard_outlined),
        label: Text(l10n.openOwnerDashboard),
      ),
      builder: (summary) => [
        Text(summary.verifiedOperator ? l10n.operatorVerified : l10n.operatorNotVerified),
        const SizedBox(height: AppSpacing.sm),
        _CountRow(label: l10n.listingsApproved, count: summary.listingCounts['approved'] ?? 0),
        _CountRow(label: l10n.listingsPendingReview, count: summary.listingCounts['pending_review'] ?? 0),
        _CountRow(label: l10n.listingsDraft, count: summary.listingCounts['draft'] ?? 0),
        _CountRow(label: l10n.listingsRejected, count: summary.listingCounts['rejected'] ?? 0),
        _CountRow(label: l10n.listingsArchived, count: summary.listingCounts['archived'] ?? 0),
      ],
    );
  }
}

class _AdminSection extends StatefulWidget {
  const _AdminSection({required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<_AdminSection> createState() => _AdminSectionState();
}

class _AdminSectionState extends State<_AdminSection> {
  late Future<AdminSummary> _summary = widget.auth.adminSummary();

  Future<void> _openDashboard() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AdminDashboardScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
    if (mounted) {
      setState(() => _summary = widget.auth.adminSummary());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SummaryCard<AdminSummary>(
      title: l10n.adminAreaTitle,
      future: _summary,
      action: FilledButton.icon(
        onPressed: _openDashboard,
        icon: const Icon(Icons.fact_check_outlined),
        label: Text(l10n.openReviewDashboard),
      ),
      builder: (summary) => [
        _CountRow(label: l10n.adminCustomers, count: summary.usersByRole['customer'] ?? 0),
        _CountRow(label: l10n.adminBoatOwners, count: summary.usersByRole['boat_owner'] ?? 0),
        _CountRow(label: l10n.adminAdministrators, count: summary.usersByRole['administrator'] ?? 0),
        _CountRow(label: l10n.adminListingsPending, count: summary.listingsPendingReview),
        _CountRow(label: l10n.adminDocumentsPending, count: summary.documentsPendingReview),
      ],
    );
  }
}

class _SummaryCard<T> extends StatelessWidget {
  const _SummaryCard({required this.title, required this.future, required this.builder, this.footer, this.action});

  final String title;
  final Future<T> future;
  final List<Widget> Function(T data) builder;
  final String? footer;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: FutureBuilder<T>(
          future: future,
          builder: (context, snapshot) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              if (snapshot.connectionState != ConnectionState.done)
                const Center(child: CircularProgressIndicator())
              else if (snapshot.hasError)
                Text(l10n.sectionLoadFailed, style: const TextStyle(color: AppColors.error))
              else
                ...builder(snapshot.requireData),
              if (footer != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(footer!, style: const TextStyle(color: AppColors.muted)),
              ],
              if (action != null) ...[
                const SizedBox(height: AppSpacing.md),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text('$count', style: Theme.of(context).textTheme.titleSmall),
        ],
      ),
    );
  }
}
