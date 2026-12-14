/// Client-side test sign-in for one mailbox.
///
/// The Mumbai project has no email test-OTP map in `supabase/config.toml`,
/// and that file is not pushed, so a dashboard test OTP is not assumed.
/// On staging, [clientTestDemoEmail] with [clientTestDemoCode] signs in to the
/// real account [qaMailboxForTestLogin]. Builds with no Supabase open an
/// on-device demo session instead.
///
/// Every other address, including other `test<N>@homizi.in` mailboxes, keeps
/// hosted OTP or the staging password path. Production must ignore this match.
const clientTestDemoEmail = 'test5@homizi.in';

const clientTestDemoCode = '000000';

/// The real staging mailbox behind a test login: `test5@homizi.in` signs in
/// as `qa+test5@homizi.in` through the `qa-test-signin` edge function, so the
/// account is stored in Supabase like any member's.
String qaMailboxForTestLogin(String email) {
  final local = email.trim().toLowerCase().split('@').first;
  return 'qa+$local@homizi.in';
}

/// True only for the labelled client test account and its fixed code.
bool isClientTestDemoAccount(String email, String code) {
  return email.trim().toLowerCase() == clientTestDemoEmail &&
      code.trim() == clientTestDemoCode;
}
