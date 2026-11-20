import '../../../core/utils/vi_normalizer.dart';
import '../../../core/strings/app_strings.dart';

class TagOrderDraft {
  const TagOrderDraft({
    required this.bookIds,
    required this.extraBlank,
    required this.contactName,
    required this.phone,
    required this.address,
    required this.note,
  });

  static const maxBooks = 9;
  static const maxBlank = 100;
  static const nameLimit = 50;
  static const addressLimit = 250;
  static const noteLimit = 500;

  final List<String> bookIds;
  final int extraBlank;
  final String contactName, phone, address, note;

  int get total => bookIds.length + extraBlank;
  String get normalizedPhone => phone.replaceAll(RegExp(r'[\s().-]'), '');

  String? get selectionError {
    if (total <= 0) return AppStrings.nfcOrderNothingSelected;
    if (bookIds.length > maxBooks ||
        extraBlank < 0 ||
        extraBlank > maxBlank ||
        bookIds.toSet().length != bookIds.length ||
        bookIds.any((id) => id.isEmpty || id.contains('/'))) {
      return AppStrings.nfcOrderSelectionInvalid(maxBooks);
    }
    return null;
  }

  String? get nameError =>
      _valid(contactName, nameLimit) ? null : AppStrings.nfcOrderNameError;
  String? get phoneError =>
      RegExp(r'^\+?[0-9]{9,15}$').hasMatch(normalizedPhone)
      ? null
      : AppStrings.nfcOrderPhoneError;
  String? get addressError =>
      _valid(address, addressLimit) ? null : AppStrings.nfcOrderAddressError;
  String? get noteError => toNfc(note.trim()).runes.length <= noteLimit
      ? null
      : AppStrings.nfcOrderNoteError;

  String? get error =>
      selectionError ?? nameError ?? phoneError ?? addressError ?? noteError;

  static bool _valid(String value, int limit) {
    final length = toNfc(value.trim()).runes.length;
    return length > 0 && length <= limit;
  }
}
