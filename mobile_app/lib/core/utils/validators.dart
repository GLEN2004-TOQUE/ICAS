/// Form validators.
///
/// Each method returns `null` when the input is acceptable and an error
/// sentence otherwise, which is exactly the contract `TextFormField.validator`
/// expects. They are used by the login and register screens that are already
/// in the project but not yet wired to Firebase Authentication.
class Validators {
  const Validators._();

  static final RegExp _emailPattern = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

  static String? email(String? value) {
    final input = value?.trim() ?? '';
    if (input.isEmpty) return 'Email address is required.';
    if (!_emailPattern.hasMatch(input)) return 'Enter a valid email address.';
    return null;
  }

  static String? password(String? value) {
    final input = value ?? '';
    if (input.isEmpty) return 'Password is required.';
    if (input.length < 6) return 'Password must be at least 6 characters.';
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if ((value ?? '').isEmpty) return 'Please confirm your password.';
    if (value != original) return 'Passwords do not match.';
    return null;
  }

  static String? required(String? value, {String field = 'This field'}) {
    if ((value?.trim() ?? '').isEmpty) return '$field is required.';
    return null;
  }

  /// Used by the settings screen when the user edits a threshold.
  static String? number(String? value, {double? min, double? max}) {
    final input = value?.trim() ?? '';
    if (input.isEmpty) return 'A number is required.';
    final parsed = double.tryParse(input);
    if (parsed == null) return 'Enter a valid number.';
    if (min != null && parsed < min) return 'Must not be below $min.';
    if (max != null && parsed > max) return 'Must not be above $max.';
    return null;
  }
}
