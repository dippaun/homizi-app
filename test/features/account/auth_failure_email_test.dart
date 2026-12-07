import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/account/auth_failure.dart';
import 'package:homizi/features/auth/otp/otp_messages.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('the built-in mailer refusing an address says no code was sent', () {
    final message = authFailureMessage(
      const AuthException(
        'Email address "priya.shah@homizi.in" cannot be used as it is not authorized',
        statusCode: '400',
        code: 'email_address_not_authorized',
      ),
    );
    expect(message, emailNotAuthorizedMessage);
    expect(message, isNot(contains('@')));
    expect(message, contains('No code was sent'));
  });

  test('the refusal is recognised without a code too', () {
    expect(
      friendlyAuthCopy(
        'Email address "that address" cannot be used as it is not authorized',
      ),
      emailNotAuthorizedMessage,
    );
  });

  test('a mail server failure says the code email was not sent', () {
    for (final raw in [
      'Error sending confirmation email',
      'Error sending magic link email',
    ]) {
      expect(
        authFailureMessage(
          AuthException(raw, statusCode: '500', code: 'unexpected_failure'),
        ),
        emailSendFailedMessage,
        reason: raw,
      );
      expect(friendlyAuthCopy(raw), emailSendFailedMessage, reason: raw);
    }
  });

  test('the new sentences are kept as they are', () {
    expect(
      friendlyAuthCopy(emailNotAuthorizedMessage),
      emailNotAuthorizedMessage,
    );
    expect(friendlyAuthCopy(emailSendFailedMessage), emailSendFailedMessage);
  });

  test('rate limits and wrong codes keep their own sentences', () {
    expect(
      authFailureMessage(
        const AuthException(
          'email rate limit exceeded',
          statusCode: '429',
          code: 'over_email_send_rate_limit',
        ),
      ),
      emailSendRateLimitMessage,
    );
    expect(
      authFailureMessage(
        const AuthException(
          'Token has expired or is invalid',
          statusCode: '403',
          code: 'otp_expired',
        ),
      ),
      expiredOtpMessage,
    );
  });
}
