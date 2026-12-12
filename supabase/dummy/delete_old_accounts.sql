-- HOMIZI: remove every account that is NOT a demo user (*.demo@homizi.test), plus its data.
-- Owner approval: Deep, 9 Dec 2026 23:24 IST ("Clear all the ID ...").
-- DATA ONLY. One transaction; any error rolls everything back. Prints before/after counts.
-- Take a backup first (see README.md). Storage files are handled separately (see step 9).
begin;

create temp table _old on commit drop as
  select id from auth.users where email is null or lower(email) not like '%.demo@homizi.test';
create temp table _oldprops on commit drop as
  select id from public.properties where host_user_id in (select id from _old);
create temp table _oldmatch on commit drop as
  select id from public.matches where participant_a in (select id from _old) or participant_b in (select id from _old);
create temp table _oldconv on commit drop as
  select conversation_id as id from public.conversation_members where user_id in (select id from _old)
  union select id from public.conversations where listing_id in (select id from _oldprops) or match_id in (select id from _oldmatch);
create temp table _oldreq on commit drop as
  select id from public.listing_requirements where user_id in (select id from _old);
create temp table _oldtargets on commit drop as
  select id from _old union select id from _oldprops union select id from _oldreq;

select 'old accounts' as what, count(*) from _old
union all select 'old listings', count(*) from _oldprops
union all select 'old matches', count(*) from _oldmatch
union all select 'old conversations', count(*) from _oldconv;

-- 1. chat
delete from public.message_reply_samples where replier_id in (select id from _old)
  or message_id in (select id from public.messages where conversation_id in (select id from _oldconv) or sender_id in (select id from _old));
delete from public.messages where conversation_id in (select id from _oldconv) or sender_id in (select id from _old);
delete from public.thread_keys where conversation_id in (select id from _oldconv) or user_low in (select id from _old) or user_high in (select id from _old);
delete from public.conversation_members where conversation_id in (select id from _oldconv) or user_id in (select id from _old);
delete from public.conversations where id in (select id from _oldconv);
-- 2. match-linked rows without cascade
delete from public.payments where match_id in (select id from _oldmatch) or user_id in (select id from _old) or payee_user_id in (select id from _old);
delete from public.agreements where match_id in (select id from _oldmatch) or created_by in (select id from _old);
delete from public.contact_consents where match_id in (select id from _oldmatch) or granted_by in (select id from _old);
delete from public.visit_requests where match_id in (select id from _oldmatch) or requester_id in (select id from _old) or property_id in (select id from _oldprops);
delete from public.reports where reporter_id in (select id from _old) or target_id in (select id from _oldtargets);
delete from public.homizi_posts where created_by in (select id from _old) or property_id in (select id from _oldprops);
update public.role_documents set reviewed_by = null where reviewed_by in (select id from _old);
-- 3. likes / swipes / leads / matching signals
delete from public.owner_leads where property_id in (select id from _oldprops) or person_user_id in (select id from _old);
delete from public.interests where actor_user_id in (select id from _old) or target_id in (select id from _oldtargets);
delete from public.card_engagements where actor_user_id in (select id from _old) or target_user_id in (select id from _old) or listing_id in (select id from _oldprops);
delete from public.fit_snapshots where viewer_id in (select id from _old) or subject_user_id in (select id from _old) or listing_id in (select id from _oldprops);
delete from public.match_signals where user_id in (select id from _old) or target_id in (select id from _oldtargets);
delete from public.listing_views where viewer_id in (select id from _old) or property_id in (select id from _oldprops);
delete from public.matches where id in (select id from _oldmatch);
-- 4. listings (photos, features, private details cascade)
delete from public.properties where id in (select id from _oldprops);
-- 5. per-user rows (most also cascade from users; explicit so nothing is left behind)
delete from public.notifications where user_id in (select id from _old);
delete from public.analytics_events where user_id in (select id from _old);
delete from public.registration_events where user_id in (select id from _old);
delete from public.learned_weights where user_id in (select id from _old);
delete from public.trial_accounts where user_id in (select id from _old);
-- 6. public.users (cascades profiles, account_*, role_*, preferences, saved searches, ...)
delete from public.users where id in (select id from _old);
-- 7. auth users (cascades identities, sessions, refresh tokens, mfa)
delete from auth.users where id in (select id from _old);
-- 8. after counts
select 'auth.users left' as what, count(*) from auth.users
union all select 'non-demo auth.users left', count(*) from auth.users where lower(email) not like '%.demo@homizi.test' or email is null
union all select 'properties left', count(*) from public.properties
union all select 'interests left', count(*) from public.interests
union all select 'conversations left', count(*) from public.conversations
union all select 'messages left', count(*) from public.messages
union all select 'notifications left', count(*) from public.notifications;
commit;
-- 9. Storage files of old accounts: rows in storage.objects whose first folder is not a live user.
--    Deleting the files needs the Storage API (service role) or the dashboard; SQL cannot remove
--    the stored bytes. List them with:
--    select bucket_id, count(*) from storage.objects o
--     where not exists (select 1 from auth.users u where u.id::text = (storage.foldername(o.name))[1])
--     group by 1;
