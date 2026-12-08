-- The sign-up mobile question said "Indian mobile, verified by OTP", but
-- no code is sent: phone OTP is not switched on for this project. The help
-- text now says what happens. Change it back when SMS OTP is live.
--
-- Approved by Deep on 8 Dec 2026. Paste docs/staging_apply_N_1208.sql on staging.
update public.registration_fields
   set help_text = 'Your 10-digit Indian mobile number.'
 where field_key = 'mobile'
   and help_text = 'Indian mobile, verified by OTP';
