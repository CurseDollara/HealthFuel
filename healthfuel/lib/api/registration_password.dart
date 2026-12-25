/// Registration only: existing passwords must remain valid at login.
const registrationPasswordHint =
    'От 8 до 72 символов, хотя бы одна латинская буква и одна цифра. Кириллица не допускается.';

String? validateRegistrationPassword(String? value) {
  final password = value ?? '';
  if (password.length < 8) return 'Пароль должен содержать не менее 8 символов';
  if (password.length > 72) return 'Пароль должен содержать не более 72 символов';
  if (password.codeUnits.any((code) => code < 32 || code > 126)) {
    return 'Используйте только латинские буквы, цифры и обычные спецсимволы';
  }
  if (!RegExp(r'[A-Za-z]').hasMatch(password)) {
    return 'Добавьте хотя бы одну латинскую букву';
  }
  if (!RegExp(r'[0-9]').hasMatch(password)) {
    return 'Добавьте хотя бы одну цифру';
  }
  return null;
}
