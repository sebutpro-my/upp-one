import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/utils/app_validators.dart';

void main() {
  group('UPP ONE AppValidators', () {
    test('Required text validation', () {
      expect(
        AppValidators.requiredText(null, 'Nama'),
        'Nama wajib diisi.',
      );

      expect(
        AppValidators.requiredText('', 'Nama'),
        'Nama wajib diisi.',
      );

      expect(
        AppValidators.requiredText('   ', 'Nama'),
        'Nama wajib diisi.',
      );

      expect(
        AppValidators.requiredText('Pegawai Ujian', 'Nama'),
        isNull,
      );
    });

    test('Required selection validation', () {
      expect(
        AppValidators.requiredSelection<String>(
          null,
          'Daerah',
        ),
        'Daerah wajib dipilih.',
      );

      expect(
        AppValidators.requiredSelection<String>(
          'Johor Bahru',
          'Daerah',
        ),
        isNull,
      );

      expect(
        AppValidators.requiredSelection<int>(
          1,
          'Sekolah',
        ),
        isNull,
      );
    });

    test('Email format validation', () {
      expect(AppValidators.email(null), isNull);
      expect(AppValidators.email(''), isNull);

      expect(
        AppValidators.email('ujian@example.com'),
        isNull,
      );

      expect(
        AppValidators.email('ujian@'),
        'Alamat e-mel tidak sah.',
      );

      expect(
        AppValidators.email('ujian example.com'),
        'Alamat e-mel tidak sah.',
      );
    });

    test('Malaysian phone format validation', () {
      for (final phone in [
        '0123456789',
        '01123456789',
        '+60123456789',
        '012-3456789',
        '03-12345678',
      ]) {
        expect(
          AppValidators.phone(phone),
          isNull,
        );
      }

      expect(
        AppValidators.phone('123abc'),
        'Nombor telefon tidak sah.',
      );

      expect(
        AppValidators.phone('0123'),
        'Nombor telefon tidak sah.',
      );

      expect(AppValidators.phone(''), isNull);
    });

    test('Minimum text length validation', () {
      expect(
        AppValidators.minLength('AB', 3, 'Kod'),
        'Kod mesti sekurang-kurangnya 3 aksara.',
      );

      expect(
        AppValidators.minLength('ABC', 3, 'Kod'),
        isNull,
      );

      expect(
        AppValidators.minLength('ABCD', 3, 'Kod'),
        isNull,
      );
    });

    test('Maximum text length validation', () {
      expect(
        AppValidators.maxLength('ABCD', 3, 'Kod'),
        'Kod tidak boleh melebihi 3 aksara.',
      );

      expect(
        AppValidators.maxLength('ABC', 3, 'Kod'),
        isNull,
      );

      expect(
        AppValidators.maxLength('', 3, 'Kod'),
        isNull,
      );
    });

    test('Number validation', () {
      expect(
        AppValidators.number('100', 'Nilai'),
        isNull,
      );

      expect(
        AppValidators.number('1500.50', 'Nilai'),
        isNull,
      );

      for (final value in [
        'abc',
        'NaN',
        'Infinity',
      ]) {
        expect(
          AppValidators.number(value, 'Nilai'),
          'Nilai mesti dalam bentuk nombor.',
        );
      }
    });

    test('Positive number validation', () {
      expect(
        AppValidators.positiveNumber(
          '1500.50',
          'Kos',
        ),
        isNull,
      );

      expect(
        AppValidators.positiveNumber('0', 'Kos'),
        'Kos mesti lebih daripada sifar.',
      );

      expect(
        AppValidators.positiveNumber('-10', 'Kos'),
        'Kos mesti lebih daripada sifar.',
      );
    });

    test('Required date validation', () {
      expect(
        AppValidators.requiredDate(null, 'Tarikh'),
        'Tarikh wajib dipilih.',
      );

      expect(
        AppValidators.requiredDate(
          DateTime(2026, 11, 30),
          'Tarikh',
        ),
        isNull,
      );
    });

    test('Date range validation', () {
      final firstDate = DateTime(2026, 1, 1);
      final lastDate = DateTime(2026, 12, 31);

      for (final date in [
        firstDate,
        DateTime(2026, 6, 15),
        lastDate,
        DateTime(2026, 12, 31, 23, 59),
      ]) {
        expect(
          AppValidators.dateRange(
            date,
            firstDate: firstDate,
            lastDate: lastDate,
          ),
          isNull,
        );
      }

      expect(
        AppValidators.dateRange(
          DateTime(2025, 12, 31),
          firstDate: firstDate,
        ),
        'Tarikh lebih awal daripada tarikh yang dibenarkan.',
      );

      expect(
        AppValidators.dateRange(
          DateTime(2027, 1, 1),
          lastDate: lastDate,
        ),
        'Tarikh melebihi tarikh yang dibenarkan.',
      );
    });

    test('Required checkbox validation', () {
      expect(
        AppValidators.requiredChecked(false),
        'Pengesahan diperlukan.',
      );

      expect(
        AppValidators.requiredChecked(null),
        'Pengesahan diperlukan.',
      );

      expect(
        AppValidators.requiredChecked(true),
        isNull,
      );

      expect(
        AppValidators.requiredChecked(
          false,
          message: 'Sila tandakan kotak.',
        ),
        'Sila tandakan kotak.',
      );
    });

    test('Combined validators return first error', () {
      final validators = <String? Function(String?)>[
        (value) =>
            AppValidators.requiredText(value, 'Kod'),
        (value) =>
            AppValidators.minLength(value, 3, 'Kod'),
        (value) =>
            AppValidators.maxLength(value, 6, 'Kod'),
      ];

      expect(
        AppValidators.combine('', validators),
        'Kod wajib diisi.',
      );

      expect(
        AppValidators.combine('AB', validators),
        'Kod mesti sekurang-kurangnya 3 aksara.',
      );

      expect(
        AppValidators.combine('ABCDEFG', validators),
        'Kod tidak boleh melebihi 6 aksara.',
      );

      expect(
        AppValidators.combine('UPP001', validators),
        isNull,
      );
    });
  });
}
