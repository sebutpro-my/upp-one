class AppValidators {
  AppValidators._();

  static String? requiredText(
    String? value,
    String label,
  ) {
    if (value == null || value.trim().isEmpty) {
      return '$label wajib diisi.';
    }

    return null;
  }

  static String? requiredSelection<T>(
    T? value,
    String label,
  ) {
    if (value == null) {
      return '$label wajib dipilih.';
    }

    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    final pattern = RegExp(
      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
    );

    if (!pattern.hasMatch(value.trim())) {
      return 'Alamat e-mel tidak sah.';
    }

    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    final cleaned = value.replaceAll(
      RegExp(r'[\s()-]'),
      '',
    );

    final pattern = RegExp(
      r'^(?:0|\+60|60)[1-9][0-9]{7,9}$',
    );

    if (!pattern.hasMatch(cleaned)) {
      return 'Nombor telefon tidak sah.';
    }

    return null;
  }

  static String? minLength(
    String? value,
    int length,
    String label,
  ) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    if (value.trim().length < length) {
      return '$label mesti sekurang-kurangnya '
          '$length aksara.';
    }

    return null;
  }

  static String? maxLength(
    String? value,
    int length,
    String label,
  ) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    if (value.trim().length > length) {
      return '$label tidak boleh melebihi '
          '$length aksara.';
    }

    return null;
  }

  static String? number(
    String? value,
    String label,
  ) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    final parsed = double.tryParse(value.trim());

    if (parsed == null || !parsed.isFinite) {
      return '$label mesti dalam bentuk nombor.';
    }

    return null;
  }

  static String? positiveNumber(
    String? value,
    String label,
  ) {
    final error = number(value, label);

    if (error != null) return error;

    if (value == null || value.trim().isEmpty) {
      return null;
    }

    final parsed = double.parse(value.trim());

    if (parsed <= 0) {
      return '$label mesti lebih daripada sifar.';
    }

    return null;
  }

  static String? requiredDate(
    DateTime? value,
    String label,
  ) {
    if (value == null) {
      return '$label wajib dipilih.';
    }

    return null;
  }

  static String? dateRange(
    DateTime? value, {
    DateTime? firstDate,
    DateTime? lastDate,
  }) {
    if (value == null) return null;

    DateTime dateOnly(DateTime date) {
      return DateTime(
        date.year,
        date.month,
        date.day,
      );
    }

    final date = dateOnly(value);

    if (firstDate != null &&
        date.isBefore(dateOnly(firstDate))) {
      return 'Tarikh lebih awal daripada '
          'tarikh yang dibenarkan.';
    }

    if (lastDate != null &&
        date.isAfter(dateOnly(lastDate))) {
      return 'Tarikh melebihi tarikh '
          'yang dibenarkan.';
    }

    return null;
  }

  static String? requiredChecked(
    bool? value, {
    String message = 'Pengesahan diperlukan.',
  }) {
    if (value != true) {
      return message;
    }

    return null;
  }

  static String? combine(
    String? value,
    List<String? Function(String?)> validators,
  ) {
    for (final validator in validators) {
      final error = validator(value);

      if (error != null) {
        return error;
      }
    }

    return null;
  }
}
