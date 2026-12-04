class PasswordPolicy {
  PasswordPolicy._();

  static const int minimumLength = 12;

  static bool hasMinimumLength(
    String password,
  ) {
    return password.length >= minimumLength;
  }

  static bool hasUppercase(
    String password,
  ) {
    return RegExp(r'[A-Z]').hasMatch(
      password,
    );
  }

  static bool hasLowercase(
    String password,
  ) {
    return RegExp(r'[a-z]').hasMatch(
      password,
    );
  }

  static bool hasNumber(
    String password,
  ) {
    return RegExp(r'[0-9]').hasMatch(
      password,
    );
  }

  static bool hasSpecialCharacter(
    String password,
  ) {
    return RegExp(
      r'[^a-zA-Z0-9\s]',
    ).hasMatch(password);
  }

  static int satisfiedRequirements(
    String password,
  ) {
    return [
      hasMinimumLength(password),
      hasUppercase(password),
      hasLowercase(password),
      hasNumber(password),
      hasSpecialCharacter(password),
    ].where((value) => value).length;
  }

  static bool isValid(
    String password,
  ) {
    return satisfiedRequirements(
          password,
        ) ==
        5;
  }

  static String? validate(
    String? password,
  ) {
    if (password == null ||
        password.trim().isEmpty) {
      return 'Kata laluan wajib diisi.';
    }

    if (!hasMinimumLength(password)) {
      return 'Kata laluan mestilah '
          'sekurang-kurangnya 12 aksara.';
    }

    if (!hasUppercase(password)) {
      return 'Kata laluan mesti '
          'mengandungi huruf besar.';
    }

    if (!hasLowercase(password)) {
      return 'Kata laluan mesti '
          'mengandungi huruf kecil.';
    }

    if (!hasNumber(password)) {
      return 'Kata laluan mesti '
          'mengandungi nombor.';
    }

    if (!hasSpecialCharacter(password)) {
      return 'Kata laluan mesti '
          'mengandungi simbol khas.';
    }

    return null;
  }

  static String? validateConfirmation({
    required String password,
    required String? confirmation,
  }) {
    if (confirmation == null ||
        confirmation.isEmpty) {
      return 'Pengesahan kata laluan '
          'wajib diisi.';
    }

    if (password != confirmation) {
      return 'Kata laluan tidak sepadan.';
    }

    return null;
  }
}
