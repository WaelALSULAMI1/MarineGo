import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/validators.dart';
import 'app_localizations.dart';

String inputErrorText(InputError error, AppLocalizations l10n) {
  return switch (error) {
    InputError.required => l10n.errorRequired,
    InputError.invalidEmail => l10n.errorInvalidEmail,
    InputError.nameNeedsLetters => l10n.errorNameNeedsLetters,
    InputError.invalidName => l10n.errorInvalidName,
    InputError.passwordTooShort => l10n.errorMinLength(PasswordPolicy.minLength),
    InputError.passwordTooLong => l10n.errorMaxLength(PasswordPolicy.maxLength),
    InputError.passwordNeedsLetterAndNumber => l10n.errorPasswordNeedsLetterAndNumber,
    InputError.passwordMismatch => l10n.errorPasswordMismatch,
    InputError.textTooShort => l10n.errorMinLength(minNameLength),
    InputError.textTooLong => l10n.errorMaxLength(maxNameLength),
    InputError.invalidDemoId => l10n.errorPassengerIdInvalid,
  };
}

/// Adapts a validator from validators.dart to the `validator` parameter of a TextFormField.
String? Function(String?) localizedValidator(InputError? Function(String?) validate, AppLocalizations l10n) {
  return (value) {
    final error = validate(value);
    return error == null ? null : inputErrorText(error, l10n);
  };
}

String authFailureText(AuthFailure failure, AppLocalizations l10n) {
  return switch (failure) {
    AuthFailure.invalidEmail => l10n.authErrorInvalidEmail,
    AuthFailure.invalidCredentials => l10n.authErrorInvalidCredentials,
    AuthFailure.emailInUse => l10n.authErrorEmailInUse,
    AuthFailure.weakPassword => l10n.authErrorWeakPassword,
    AuthFailure.accountDisabled => l10n.authErrorAccountDisabled,
    AuthFailure.tooManyAttempts => l10n.authErrorTooManyAttempts,
    AuthFailure.network => l10n.authErrorNetwork,
    AuthFailure.sessionExpired => l10n.sessionExpiredNotice,
    AuthFailure.profileExists => l10n.authErrorProfileExists,
    AuthFailure.unavailable => l10n.authErrorUnavailable,
  };
}

String roleLabel(UserRole role, AppLocalizations l10n) {
  return switch (role) {
    UserRole.customer => l10n.roleCustomer,
    UserRole.boatOwner => l10n.roleBoatOwner,
    UserRole.administrator => l10n.roleAdministrator,
  };
}
