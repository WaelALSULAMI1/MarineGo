enum InputError {
  required,
  invalidEmail,
  nameNeedsLetters,
  invalidName,
  passwordTooShort,
  passwordTooLong,
  passwordNeedsLetterAndNumber,
  passwordMismatch,
  textTooShort,
  textTooLong,
  invalidDemoId,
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
final _whitespace = RegExp(r'\s+');

// Letters of any script with their accents or Arabic diacritics (\p{M}), spaces and the punctuation
// found in real names ("O'Brien", "Al-Ahmad", "Jr."). Business names may also contain digits and ",&()/".
// The backend applies the same rules (backend/app/users.py).
final _nameCharacters = RegExp(r"^[\p{L}\p{M} '’\-.]+$", unicode: true);
final _businessNameCharacters = RegExp(r"^[\p{L}\p{M}\p{Nd} '’\-.,&()/]+$", unicode: true);

/// Removes accidental spaces and lower-cases the address, as Firebase does. Never used on passwords.
String normalizeEmail(String input) => input.trim().toLowerCase();

/// Removes surrounding spaces and collapses repeated spaces between name parts, as the server does.
String normalizeName(String input) => input.trim().split(_whitespace).join(' ');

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

/// Passenger ID numbers in this prototype are fictional: DEMO followed by 1 to 16 letters or digits, for example
/// DEMO482913. Real national ID, iqama or passport numbers are refused here and by the server
/// (backend/app/passengers.py).
const demoIdPrefix = 'DEMO';
const maxIdNumberLength = 20;
final _demoId = RegExp(r'^DEMO[A-Z0-9]{1,16}$');

/// Upper case without spaces, as the server stores it.
String normalizeIdNumber(String input) => input.replaceAll(_whitespace, '').toUpperCase();

InputError? validateDemoIdNumber(String? input) {
  final id = normalizeIdNumber(input ?? '');
  if (id.isEmpty) {
    return InputError.required;
  }
  return _demoId.hasMatch(id) ? null : InputError.invalidDemoId;
}

/// A person's name in Arabic, English or any other script, with spaces, hyphens, apostrophes and periods.
InputError? validateFullName(String? input) => _validateName(input, _nameCharacters);

/// A boat owner's business name, which may also contain digits, for example "7 Seas Boats".
InputError? validateBusinessName(String? input) => _validateName(input, _businessNameCharacters);

InputError? _validateName(String? input, RegExp allowedCharacters) {
  final name = normalizeName(input ?? '');
  if (name.isEmpty) {
    return InputError.required;
  }
  if (name.length < minNameLength) {
    return InputError.textTooShort;
  }
  if (name.length > maxNameLength) {
    return InputError.textTooLong;
  }
  if (!_letter.hasMatch(name)) {
    return InputError.nameNeedsLetters;
  }
  return allowedCharacters.hasMatch(name) ? null : InputError.invalidName;
}
