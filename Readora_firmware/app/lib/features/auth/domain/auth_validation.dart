import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';

abstract final class AuthValidation {
  static String? name(String? input) {
    final value = toNfc(input?.trim() ?? '');
    return value.isEmpty || value.runes.length > 50
        ? AppStrings.nameInvalid
        : null;
  }

  static String? email(String? input) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(input?.trim() ?? '')
      ? null
      : AppStrings.emailInvalid;

  static String? password(String? input) =>
      input?.isNotEmpty == true ? null : AppStrings.passwordRequired;

  static String? newPassword(String? input) {
    final value = input ?? '';
    return value.runes.length >= 8 &&
            RegExp(r'\p{L}', unicode: true).hasMatch(value) &&
            RegExp(r'[0-9]').hasMatch(value)
        ? null
        : AppStrings.passwordRule;
  }
}
