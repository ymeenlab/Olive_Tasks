/// Form rules, kept apart from the widgets so they can be unit tested.
class Validators {
  static String? name(String? value) {
    final length = value?.trim().length ?? 0;
    return length < 2 || length > 60 ? 'Enter 2 to 60 characters' : null;
  }

  static String? email(String? value) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(value?.trim() ?? '')
          ? null
          : 'Enter a valid email address';

  static String? password(String? value) {
    final text = value ?? '';
    if (text.length < 8) return 'Use at least 8 characters';
    if (text.length > 64) return 'Use at most 64 characters';
    if (!RegExp(r'^[\x20-\x7E]+$').hasMatch(text)) return 'Use English letters, digits and symbols';
    if (!RegExp('[A-Za-z]').hasMatch(text) || !RegExp('[0-9]').hasMatch(text)) {
      return 'Include a letter and a number';
    }
    return null;
  }

  static String? confirm(String? value, String password) =>
      value == password ? null : 'Passwords do not match';

  static String? title(String? value) =>
      (value?.trim().isEmpty ?? true) ? 'Title is required' : null;
}
