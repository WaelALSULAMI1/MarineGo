import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/user_profile.dart';
import '../services/auth_controller.dart';
import 'centered_content.dart';
import 'status_message.dart';

/// Shows [builder] only while a boat owner is signed in, for example after the session expires on an owner screen.
/// This only decides what is displayed; the server checks the role on every owner request.
class OwnerGate extends StatelessWidget {
  const OwnerGate({super.key, required this.auth, required this.builder});

  final AuthController auth;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        if (auth.profile?.role == UserRole.boatOwner) {
          return builder(context);
        }
        final l10n = AppLocalizations.of(context);
        return ListView(
          children: [
            CenteredContent(
              child: StatusMessage(
                icon: Icons.lock_outline,
                title: l10n.ownerOnlyTitle,
                message: auth.sessionExpired ? l10n.sessionExpiredNotice : l10n.ownerOnlyHint,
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
