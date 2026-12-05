-- Two users can open a direct conversation. The thread-key trigger used
-- min(uuid), which does not exist, and made every chat fail.
begin;
select no_plan();

select tests.create_supabase_user('s25_a', 's25_a@example.test', '+910000000251');
select tests.create_supabase_user('s25_b', 's25_b@example.test', '+910000000252');

update public.users set status = 'active'
where id in (tests.get_supabase_uid('s25_a'), tests.get_supabase_uid('s25_b'));

select tests.authenticate_as('s25_a');
set local role authenticated;

select lives_ok(
  $$ select public.get_or_create_direct_conversation(tests.get_supabase_uid('s25_b')) $$,
  'creating a conversation between two users succeeds'
);

select is(
  public.get_or_create_direct_conversation(tests.get_supabase_uid('s25_b')),
  public.get_or_create_direct_conversation(tests.get_supabase_uid('s25_b')),
  'opening the same pair again returns the same conversation'
);

reset role;

select is(
  (select count(*)::int from public.thread_keys k
    where k.user_low = least(tests.get_supabase_uid('s25_a'), tests.get_supabase_uid('s25_b'))
      and k.user_high = greatest(tests.get_supabase_uid('s25_a'), tests.get_supabase_uid('s25_b'))),
  1,
  'the thread key is stored with the lower and higher user ids'
);

select tests.authenticate_as('s25_b');
set local role authenticated;
select lives_ok(
  $$ insert into public.messages (conversation_id, sender_id, body)
     select k.conversation_id, auth.uid(), 'hello'
     from public.thread_keys k
     where auth.uid() in (k.user_low, k.user_high)
     limit 1 $$,
  'the other member can send a message in the conversation'
);
reset role;

select * from finish();
rollback;
