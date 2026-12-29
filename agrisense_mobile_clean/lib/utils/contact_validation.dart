import '../models/country.dart';

class ContactValidation {
  const ContactValidation._();

  static final _emailRegex = RegExp(r'^.+@.+\..+$');

  static bool isValidEmail(String value) {
    final email = value.trim().toLowerCase();
    if (email.length < 3 || email.length > 254) return false;
    return _emailRegex.hasMatch(email);
  }

  /// Écrit un numéro au format international. Sans indicatif, c'est celui du
  /// pays choisi : « 06 12 34 56 78 » devient « +33612345678 » en France.
  static String normalizePhone(String value, {Country? country}) {
    final dialCode = (country ?? Country.current).dialCode;
    var phone = value.trim().replaceAll(RegExp(r'[\s().-]+'), '');
    if (phone.startsWith('00')) {
      phone = '+${phone.substring(2)}';
    } else if ('+$phone'.startsWith(dialCode) &&
        phone.length == dialCode.length + 8) {
      phone = '+$phone';
    } else if (phone.startsWith('0') && phone.length == 10) {
      phone = '$dialCode${phone.substring(1)}';
    }
    // « +33 (0)6 12… » : le zéro ne se compose qu'à l'intérieur du pays.
    return phone.replaceFirstMapped(
      RegExp(r'^\+(212|33)0'),
      (match) => '+${match[1]}',
    );
  }

  /// Dit ce qui manque à un numéro saisi, ou rien s'il est complet.
  static String? phoneProblem(String typed, Country country) {
    final phone = normalizePhone(typed, country: country);
    // Indicatif compris, un numéro compte neuf chiffres de plus.
    final isShort =
        phone.startsWith(country.dialCode) &&
        phone.length < country.dialCode.length + 9;
    return isShort || !isValidPhone(phone)
        ? 'Indiquez un numéro complet, par exemple ${country.phoneExample}'
        : null;
  }

  static bool isValidPhone(String value) =>
      RegExp(r'^\+?[0-9]{9,20}$').hasMatch(normalizePhone(value));
}
