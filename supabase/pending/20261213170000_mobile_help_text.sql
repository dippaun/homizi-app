-- The sign-up mobile question said "Indian mobile, verified by OTP", but
-- no code is sent: phone OTP is not switched on for this project. The help
-- text now says what happens. Change it back when SMS OTP is live.
--
-- Pending: Deep chose on 9 Dec 2026 to leave staging as is. Apply only with his yes.
update public.registration_fields
   set help_text = 'Your 10-digit Indian mobile number.'
 where field_key = 'mobile'
   and help_text = 'Indian mobile, verified by OTP';
