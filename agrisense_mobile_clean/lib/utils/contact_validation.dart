class ContactValidation {
  const ContactValidation._();

  static final _emailRegex = RegExp(r'^.+@.+\..+$');

  static bool isValidEmail(String value) {
    final email = value.trim().toLowerCase();
    if (email.length < 3 || email.length > 254) return false;
    return _emailRegex.hasMatch(email);
  }

  static String normalizeMoroccanPhone(String value) {
    var phone = value.trim().replaceAll(RegExp(r'[\s().-]+'), '');
    if (phone.startsWith('00')) {
      phone = '+${phone.substring(2)}';
    } else if (phone.startsWith('212')) {
      phone = '+$phone';
    } else if (phone.startsWith('0') && phone.length == 10) {
      phone = '+212${phone.substring(1)}';
    }
    return phone;
  }

  static bool isValidMoroccanPhone(String value) {
    final phone = normalizeMoroccanPhone(value);
    return RegExp(r'^\+?[0-9]{6,20}$').hasMatch(phone);
  }
}
