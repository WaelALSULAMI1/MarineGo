import 'package:flutter/foundation.dart' show kDebugMode;

import '../models/user_profile.dart';

/// An existing account offered as a one-tap sign-in during a local demonstration. [role] is only the button's
/// label: what the user may do comes from the role the server returns, as after any sign-in.
class DemoAccount {
  const DemoAccount(this.role, this.email, this.password);

  final UserRole role;
  final String email;
  final String password;

  bool get isConfigured => email != '' && password != '';
}

/// The accounts of the local, Git-ignored `demo_accounts.json`, passed with `--dart-define-from-file`. Off unless that
/// file sets `DEMO_SIGN_IN` to true.
///
/// [kDebugMode] is a compile-time constant, so in a release or profile build this list is the empty constant and the
/// compiler never sees a credential to include, even if the file is passed by mistake.
const List<DemoAccount> demoAccounts = kDebugMode && bool.fromEnvironment('DEMO_SIGN_IN')
    ? [
        DemoAccount(
          UserRole.customer,
          String.fromEnvironment('DEMO_CUSTOMER_EMAIL'),
          String.fromEnvironment('DEMO_CUSTOMER_PASSWORD'),
        ),
        DemoAccount(
          UserRole.boatOwner,
          String.fromEnvironment('DEMO_OWNER_EMAIL'),
          String.fromEnvironment('DEMO_OWNER_PASSWORD'),
        ),
        DemoAccount(
          UserRole.administrator,
          String.fromEnvironment('DEMO_ADMIN_EMAIL'),
          String.fromEnvironment('DEMO_ADMIN_PASSWORD'),
        ),
      ]
    : [];
