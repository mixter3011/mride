abstract final class AuthEmail {
  static const _instituteDomain = String.fromEnvironment(
    'MRIDE_INSTITUTE_DOMAIN',
    defaultValue: 'mriu.edu.in',
  );
  static const hint = 'name@$_instituteDomain';
  static const domainNotAllowed = 'Use an eligible MRIIRS faculty email.';

  static String? validate(String? value) {
    final parts = (value ?? '').trim().split('@');
    if (parts.length == 2 &&
        parts.every(
          (part) => part.isNotEmpty && !RegExp(r'\s').hasMatch(part),
        )) {
      return null;
    }
    return 'Enter a valid email address.';
  }
}
