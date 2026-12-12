import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/registration/mobile_otp_field.dart';

void main() {
  test('no code button works until a valid Indian mobile is typed', () {
    expect(
      mobileOtpState(
        typed: '12345',
        phoneVerified: false,
        verifiedE164: '',
        phoneCodesOn: true,
      ),
      MobileOtpState.invalid,
    );
  });

  test('a typed valid number can get a code when phone codes are on', () {
    expect(
      mobileOtpState(
        typed: '98765 43210',
        phoneVerified: false,
        verifiedE164: '',
        phoneCodesOn: true,
      ),
      MobileOtpState.ready,
    );
  });

  test('only the same verified number shows as verified', () {
    expect(
      mobileOtpState(
        typed: '9876543210',
        phoneVerified: true,
        verifiedE164: '+919876543210',
        phoneCodesOn: true,
      ),
      MobileOtpState.verified,
    );
    expect(
      mobileOtpState(
        typed: '9123456780',
        phoneVerified: true,
        verifiedE164: '+919876543210',
        phoneCodesOn: true,
      ),
      MobileOtpState.ready,
    );
  });

  test('with phone codes off the number is kept for later', () {
    expect(
      mobileOtpState(
        typed: '9876543210',
        phoneVerified: false,
        verifiedE164: '',
        phoneCodesOn: false,
      ),
      MobileOtpState.off,
    );
  });
}
