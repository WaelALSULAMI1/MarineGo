import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/auth_messages.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/centered_content.dart';
import '../widgets/language_button.dart';
import '../widgets/notice_banner.dart';
import '../widgets/status_message.dart';
import 'auth_forms.dart';

/// Sign-in, sign-up, profile setup and the signed-in account, depending on the session state.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _showRegister = false;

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
          onSignOut: () {
            setState(() => _showRegister = false);
            auth.signOut();
          },
        ),
    };
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView({required this.auth, required this.profile, required this.onSignOut});

  final AuthController auth;
  final UserProfile profile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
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
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        switch (profile.role) {
          UserRole.customer => NoticeBanner(message: l10n.customerAreaHint),
          UserRole.boatOwner => _OwnerSection(auth: auth),
          UserRole.administrator => _AdminSection(auth: auth),
        },
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          onPressed: auth.isBusy ? null : onSignOut,
          icon: const Icon(Icons.logout),
          label: Text(l10n.signOut),
        ),
      ],
    );
  }
}

class _OwnerSection extends StatefulWidget {
  const _OwnerSection({required this.auth});

  final AuthController auth;

  @override
  State<_OwnerSection> createState() => _OwnerSectionState();
}

class _OwnerSectionState extends State<_OwnerSection> {
  late final Future<OwnerSummary> _summary = widget.auth.ownerSummary();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SummaryCard<OwnerSummary>(
      title: l10n.ownerAreaTitle,
      future: _summary,
      footer: l10n.ownerToolsComingSoon,
      builder: (summary) => [
        Text(summary.verifiedOperator ? l10n.operatorVerified : l10n.operatorNotVerified),
        const SizedBox(height: AppSpacing.sm),
        _CountRow(label: l10n.listingsApproved, count: summary.listingCounts['approved'] ?? 0),
        _CountRow(label: l10n.listingsPendingReview, count: summary.listingCounts['pending_review'] ?? 0),
        _CountRow(label: l10n.listingsDraft, count: summary.listingCounts['draft'] ?? 0),
        _CountRow(label: l10n.listingsRejected, count: summary.listingCounts['rejected'] ?? 0),
      ],
    );
  }
}

class _AdminSection extends StatefulWidget {
  const _AdminSection({required this.auth});

  final AuthController auth;

  @override
  State<_AdminSection> createState() => _AdminSectionState();
}

class _AdminSectionState extends State<_AdminSection> {
  late final Future<AdminSummary> _summary = widget.auth.adminSummary();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SummaryCard<AdminSummary>(
      title: l10n.adminAreaTitle,
      future: _summary,
      footer: l10n.adminToolsComingSoon,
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
  const _SummaryCard({required this.title, required this.future, required this.footer, required this.builder});

  final String title;
  final Future<T> future;
  final String footer;
  final List<Widget> Function(T data) builder;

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
              const SizedBox(height: AppSpacing.md),
              Text(footer, style: const TextStyle(color: AppColors.muted)),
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
