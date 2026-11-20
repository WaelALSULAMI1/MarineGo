enum InputError {
  required,
  invalidEmail,
  passwordTooShort,
  passwordTooLong,
  passwordNeedsLetterAndNumber,
  passwordMismatch,
  textTooShort,
  textTooLong,
}

abstract final class PasswordPolicy {
  static const minLength = 8;
  static const maxLength = 128;
}

const maxEmailLength = 254;
const minNameLength = 2;
const maxNameLength = 150;

// The "valid e-mail address" rule from the HTML Living Standard (used by <input type="email">),
// changed to require at least one dot in the domain, as the database does.
final _emailPattern = RegExp(
  r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+"
  r'@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?'
  r'(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$',
);
final _letter = RegExp(r'\p{L}', unicode: true);
final _digit = RegExp(r'\p{Nd}', unicode: true);

/// Removes accidental spaces and lower-cases the address, as Firebase does. Never used on passwords.
String normalizeEmail(String input) => input.trim().toLowerCase();

InputError? validateEmail(String? input) {
  final email = normalizeEmail(input ?? '');
  if (email.isEmpty) {
    return InputError.required;
  }
  if (email.length > maxEmailLength || !_emailPattern.hasMatch(email)) {
    return InputError.invalidEmail;
  }
  return null;
}

/// Sign-in only checks that a password was typed; existing passwords are not re-checked against the policy.
InputError? validateSignInPassword(String? input) {
  return (input ?? '').trim().isEmpty ? InputError.required : null;
}

InputError? validateNewPassword(String? input) {
  final password = input ?? '';
  if (password.trim().isEmpty) {
    return InputError.required;
  }
  if (password.length < PasswordPolicy.minLength) {
    return InputError.passwordTooShort;
  }
  if (password.length > PasswordPolicy.maxLength) {
    return InputError.passwordTooLong;
  }
  if (!_letter.hasMatch(password) || !_digit.hasMatch(password)) {
    return InputError.passwordNeedsLetterAndNumber;
  }
  return null;
}

InputError? validatePasswordConfirmation(String password, String? confirmation) {
  if ((confirmation ?? '').isEmpty) {
    return InputError.required;
  }
  return confirmation == password ? null : InputError.passwordMismatch;
}

/// For the full name and business name, which the server trims and limits the same way.
InputError? validateName(String? input) {
  final name = (input ?? '').trim();
  if (name.isEmpty) {
    return InputError.required;
  }
  if (name.length < minNameLength) {
    return InputError.textTooShort;
  }
  return name.length > maxNameLength ? InputError.textTooLong : null;
}
