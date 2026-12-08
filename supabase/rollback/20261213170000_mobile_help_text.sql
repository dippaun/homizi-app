update public.registration_fields
   set help_text = 'Indian mobile, verified by OTP'
 where field_key = 'mobile'
   and help_text = 'Your 10-digit Indian mobile number.';
