import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import 'centered_content.dart';
import 'status_message.dart';

/// Shows [builder] only while a user with [role] is signed in, for example after the session expires on a
/// customer, boat owner or administrator screen. This only decides what is displayed; the server checks the role on
/// every request.
class RoleGate extends StatelessWidget {
  const RoleGate({super.key, required this.auth, required this.role, required this.builder});

  final AuthController auth;
  final UserRole role;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        if (auth.profile?.role == role) {
          return builder(context);
        }
        final l10n = AppLocalizations.of(context);
        final (title, hint) = switch (role) {
          UserRole.administrator => (l10n.adminOnlyTitle, l10n.adminOnlyHint),
          UserRole.boatOwner => (l10n.ownerOnlyTitle, l10n.ownerOnlyHint),
          UserRole.customer => (l10n.customerOnlyTitle, l10n.customerOnlyHint),
        };
        return ListView(
          children: [
            CenteredContent(
              child: StatusMessage(
                icon: Icons.lock_outline,
                title: title,
                message: auth.sessionExpired ? l10n.sessionExpiredNotice : hint,
                actionLabel: l10n.backToTrips,
                onAction: () => Navigator.of(context).popUntil((route) => route.isFirst),
              ),
            ),
          ],
        );
      },
    );
  }
}
