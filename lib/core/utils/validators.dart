/// Form validation helpers returning user-friendly messages.
abstract final class Validators {
  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your email address.';
    }
    if (!_emailPattern.hasMatch(trimmed)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value, {int minLength = 8}) {
    final text = value ?? '';
    if (text.isEmpty) {
      return 'Please enter your password.';
    }
    if (text.length < minLength) {
      return 'Password must be at least $minLength characters.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if ((value ?? '').isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != original) {
      return 'Passwords do not match.';
    }
    return null;
  }

  static String? requiredText(String? value, {required String fieldName}) {
    if ((value?.trim() ?? '').isEmpty) {
      return 'Please enter $fieldName.';
    }
    return null;
  }

  static String? medicineName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter the medicine name.';
    }
    if (trimmed.length > 120) {
      return 'Medicine name must be 120 characters or fewer.';
    }
    return null;
  }

  static String? positiveNumber(String? value, {required String fieldName}) {
    final trimmed = value?.trim() ?? '';
    final parsed = double.tryParse(trimmed);
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return 'Please enter a valid $fieldName greater than 0.';
    }
    return null;
  }

  static String? nonNegativeNumber(String? value, {required String fieldName}) {
    final trimmed = value?.trim() ?? '';
    final parsed = double.tryParse(trimmed);
    if (parsed == null || !parsed.isFinite || parsed < 0) {
      return 'Please enter a valid $fieldName (0 or more).';
    }
    return null;
  }

  static String? dateOfBirth(DateTime? value, {DateTime? now}) {
    if (value == null) return null;
    final today = now ?? DateTime.now();
    if (!value.isAfter(DateTime(1900, 1, 1))) {
      return 'Date of birth must be after 1900-01-01.';
    }
    if (value.isAfter(DateTime(today.year, today.month, today.day))) {
      return 'Date of birth cannot be in the future.';
    }
    return null;
  }
}
