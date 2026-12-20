import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/utils/form_validators.dart';

void main() {
  group('FormValidators', () {
    test('validates email addresses', () {
      expect(FormValidators.email(null), 'Email address is required');
      expect(FormValidators.email('   '), 'Email address is required');
      expect(
        FormValidators.email('invalid-email'),
        'Enter a valid email address',
      );
      expect(FormValidators.email('user@company.com'), isNull);
    });

    test('validates required password', () {
      expect(FormValidators.requiredPassword(null), 'Password is required');
      expect(FormValidators.requiredPassword(''), 'Password is required');
      expect(FormValidators.requiredPassword('secret'), isNull);
    });

    test(
      'enforces strong password policy (8+ chars, uppercase, special char)',
      () {
        expect(FormValidators.strongPassword(''), 'New password is required');
        expect(
          FormValidators.strongPassword('Short1!'),
          'Password must be at least 8 characters',
        );
        expect(
          FormValidators.strongPassword('lowercase1!'),
          'Password must contain at least one uppercase letter',
        );
        expect(
          FormValidators.strongPassword('Uppercase123'),
          'Password must contain at least one special character',
        );
        expect(FormValidators.strongPassword('StrongPass1!'), isNull);
      },
    );

    test('validates confirmPassword matching', () {
      expect(
        FormValidators.confirmPassword('', 'StrongPass1!'),
        'Please confirm your password',
      );
      expect(
        FormValidators.confirmPassword('Mismatch1!', 'StrongPass1!'),
        'Passwords do not match',
      );
      expect(
        FormValidators.confirmPassword('StrongPass1!', 'StrongPass1!'),
        isNull,
      );
    });
  });
}
