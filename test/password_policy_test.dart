import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/utils/password_policy.dart';

void main() {
  const validPassword = 'UjianUPP123!';

  test(
    'Minimum password length is twelve',
    () {
      expect(
        PasswordPolicy.minimumLength,
        12,
      );
    },
  );

  test(
    'Empty password is rejected',
    () {
      expect(
        PasswordPolicy.validate(null),
        isNotNull,
      );

      expect(
        PasswordPolicy.validate(''),
        isNotNull,
      );

      expect(
        PasswordPolicy.validate('   '),
        isNotNull,
      );

      expect(
        PasswordPolicy.isValid(''),
        isFalse,
      );
    },
  );

  test(
    'Password shorter than twelve characters is rejected',
    () {
      const password = 'Abc123!';

      expect(
        PasswordPolicy.hasMinimumLength(
          password,
        ),
        isFalse,
      );

      expect(
        PasswordPolicy.validate(password),
        isNotNull,
      );
    },
  );

  test(
    'Password without uppercase is rejected',
    () {
      const password = 'ujianupp123!';

      expect(
        PasswordPolicy.hasUppercase(
          password,
        ),
        isFalse,
      );

      expect(
        PasswordPolicy.isValid(password),
        isFalse,
      );

      expect(
        PasswordPolicy.validate(password),
        isNotNull,
      );
    },
  );

  test(
    'Password without lowercase is rejected',
    () {
      const password = 'UJIANUPP123!';

      expect(
        PasswordPolicy.hasLowercase(
          password,
        ),
        isFalse,
      );

      expect(
        PasswordPolicy.isValid(password),
        isFalse,
      );

      expect(
        PasswordPolicy.validate(password),
        isNotNull,
      );
    },
  );

  test(
    'Password without number is rejected',
    () {
      const password = 'UjianUPPAbc!';

      expect(
        PasswordPolicy.hasNumber(
          password,
        ),
        isFalse,
      );

      expect(
        PasswordPolicy.isValid(password),
        isFalse,
      );

      expect(
        PasswordPolicy.validate(password),
        isNotNull,
      );
    },
  );

  test(
    'Password without special character is rejected',
    () {
      const password = 'UjianUPP1234';

      expect(
        PasswordPolicy.hasSpecialCharacter(
          password,
        ),
        isFalse,
      );

      expect(
        PasswordPolicy.isValid(password),
        isFalse,
      );

      expect(
        PasswordPolicy.validate(password),
        isNotNull,
      );
    },
  );

  test(
    'Whitespace does not satisfy special character rule',
    () {
      const password = 'UjianUPP123 ';

      expect(
        PasswordPolicy.hasSpecialCharacter(
          password,
        ),
        isFalse,
      );

      expect(
        PasswordPolicy.isValid(password),
        isFalse,
      );
    },
  );

  test(
    'Valid password satisfies all five requirements',
    () {
      expect(
        PasswordPolicy.isValid(
          validPassword,
        ),
        isTrue,
      );

      expect(
        PasswordPolicy.validate(
          validPassword,
        ),
        isNull,
      );

      expect(
        PasswordPolicy.satisfiedRequirements(
          validPassword,
        ),
        5,
      );
    },
  );

  test(
    'Requirement count reflects password composition',
    () {
      expect(
        PasswordPolicy.satisfiedRequirements(
          '',
        ),
        0,
      );

      expect(
        PasswordPolicy.satisfiedRequirements(
          'abc',
        ),
        1,
      );

      expect(
        PasswordPolicy.satisfiedRequirements(
          'Abc123!',
        ),
        4,
      );

      expect(
        PasswordPolicy.satisfiedRequirements(
          validPassword,
        ),
        5,
      );
    },
  );

  test(
    'Empty or mismatched confirmation is rejected',
    () {
      for (final confirmation in [
        null,
        '',
        'Different123!',
        'ujianUPP123!',
      ]) {
        expect(
          PasswordPolicy.validateConfirmation(
            password: validPassword,
            confirmation: confirmation,
          ),
          isNotNull,
        );
      }
    },
  );

  test(
    'Exact confirmation is accepted without normalization',
    () {
      expect(
        PasswordPolicy.validateConfirmation(
          password: validPassword,
          confirmation: validPassword,
        ),
        isNull,
      );

      expect(
        PasswordPolicy.validateConfirmation(
          password: validPassword,
          confirmation: '$validPassword ',
        ),
        isNotNull,
      );
    },
  );
}
