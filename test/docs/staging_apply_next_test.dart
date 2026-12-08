import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'staging_apply_next covers every migration after staging_apply',
    () {
      final apply = File('docs/staging_apply.sql').readAsStringSync();
      final next = File('docs/staging_apply_next.sql').readAsStringSync();
      final later = File('docs/staging_apply_C_1017.sql').readAsStringSync();
      final listings = File('docs/staging_apply_B_1017.sql').readAsStringSync();
      final owners = File('docs/staging_apply_B_1017b.sql').readAsStringSync();
      final tools = File('docs/staging_apply_C_1017b.sql').readAsStringSync();
      final search = File('docs/staging_apply_A_1017b.sql').readAsStringSync();
      final sliceD = File('docs/staging_apply_D_1017b.sql').readAsStringSync();
      final sliceE = File('docs/staging_apply_E_1017c.sql').readAsStringSync();
      final sliceF = File('docs/staging_apply_F_1017c.sql').readAsStringSync();
      final sliceH = File('docs/staging_apply_H_1017.sql').readAsStringSync();
      final sliceJ = File('docs/staging_apply_J_1019.sql').readAsStringSync();
      final sliceK = File('docs/staging_apply_K_1019.sql').readAsStringSync();
      final sliceL = File('docs/staging_apply_L_1019.sql').readAsStringSync();
      final sliceM = File('docs/staging_apply_M_1019.sql').readAsStringSync();
      final sliceN = File('docs/staging_apply_N_1020.sql').readAsStringSync();
      final sliceWs2 = File(
        'docs/staging_apply_WS2_1021.sql',
      ).readAsStringSync();
      final sliceWs3 = File(
        'docs/staging_apply_WS3_1021.sql',
      ).readAsStringSync();
      final sliceWs4 = File(
        'docs/staging_apply_WS4_1021.sql',
      ).readAsStringSync();
      final sliceWs5 = File(
        'docs/staging_apply_WS5_1021.sql',
      ).readAsStringSync();
      final sliceMatch = File(
        'docs/staging_apply_MATCH_1022.sql',
      ).readAsStringSync();
      final sliceHost = File(
        'docs/staging_apply_HOST_1022.sql',
      ).readAsStringSync();
      final sliceListing = File(
        'docs/staging_apply_LISTING_WIZARD_1022.sql',
      ).readAsStringSync();
      final sliceAdvisor = File(
        'docs/staging_apply_ADVISOR_1031.sql',
      ).readAsStringSync();
      final sliceTags = File(
        'docs/staging_apply_TAGS_1106.sql',
      ).readAsStringSync();
      final migrations =
          Directory('supabase/migrations')
              .listSync()
              .whereType<File>()
              .where((file) => file.path.endsWith('.sql'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));

      expect(migrations, isNotEmpty);
      expect(next, contains('on conflict (version) do update'));
      expect(later, contains('on conflict (version) do update'));
      expect(listings, contains('on conflict (version) do update'));
      expect(owners, contains('on conflict (version) do update'));
      expect(search, contains('on conflict (version) do update'));
      expect(search, isNot(contains(r'\i ')));
      expect(sliceD, contains('on conflict (version) do update'));
      expect(sliceE, contains('on conflict (version) do update'));
      expect(sliceE, isNot(contains(r'\i ')));
      expect(next, contains('reset role'));
      expect(next, isNot(contains(r'\i ')));
      expect(later, isNot(contains(r'\i ')));
      expect(listings, isNot(contains(r'\i ')));
      expect(owners, isNot(contains(r'\i ')));
      expect(tools, contains('on conflict (version) do update'));
      expect(tools, isNot(contains(r'\i ')));
      expect(tools, contains('notification_preferences'));
      expect(tools, contains('inventory-photos'));
      expect(sliceD, isNot(contains(r'\i ')));
      expect(sliceF, contains('on conflict (version) do update'));
      expect(sliceF, contains('filter coverage gaps'));
      expect(sliceF, contains('d1000201-0000-4000-8000-000000000201'));
      expect(sliceF, isNot(contains(r'\i ')));
      expect(sliceH, contains('on conflict (version) do update'));
      expect(sliceH, contains('live_identity_checks'));
      expect(sliceH, isNot(contains(r'\i ')));
      expect(sliceJ, contains('on conflict (version) do update'));
      expect(sliceJ, contains('profiles.primary_role'));
      expect(sliceJ, contains('add column if not exists primary_role'));
      expect(sliceJ, isNot(contains(r'\i ')));
      expect(sliceK, contains('on conflict (version) do update'));
      expect(sliceK, contains('listing_verified'));
      expect(sliceK, contains('test@homizi.in'));
      expect(sliceK, isNot(contains(r'\i ')));
      expect(sliceL, contains('on conflict (version) do update'));
      expect(sliceL, contains('roommate_compatibility'));
      expect(sliceL, contains('list_roommate_seekers'));
      expect(
        sliceL,
        contains('create table if not exists public.roommate_profiles'),
      );
      expect(sliceL, isNot(contains(r'\i ')));
      expect(sliceM, contains('on conflict (version) do update'));
      expect(sliceM, contains('staging_create_test_user'));
      expect(sliceM, contains("values ('test_accounts_enabled', true)"));
      expect(sliceM, contains('private.staging_secrets'));
      expect(sliceM, contains('^test[1-9][0-9]{0,3}@homizi\\.in\$'));
      expect(sliceM, isNot(contains(r'\i ')));
      expect(sliceN, contains('on conflict (version) do update'));
      expect(sliceN, contains('staging_create_test_user'));
      expect(sliceN, contains('staging_purge_test_users'));
      expect(sliceN, contains('private.staging_secrets'));
      expect(sliceN, contains('test_password'));
      expect(sliceN, isNot(contains(r'\i ')));
      expect(sliceN, isNot(contains('REDACTED_STAGING_PASSWORD')));
      expect(sliceN, isNot(contains('insert into private.staging_secrets')));
      expect(sliceWs2, contains('on conflict (version) do update'));
      expect(sliceWs2, contains('owner_lead_kind'));
      expect(sliceWs2, contains('owner_leads'));
      expect(sliceWs2, contains('20261020120000_owner_lead_inbox.sql'));
      expect(sliceWs2, isNot(contains(r'\i ')));
      expect(sliceWs2, isNot(contains('sb_secret_')));
      expect(sliceWs3, contains('on conflict (version) do update'));
      expect(sliceWs3, contains('listing_caption_issue'));
      expect(sliceWs3, contains('property_photos.caption'));
      expect(sliceWs3, contains('20261020130000_listing_media_captions.sql'));
      expect(sliceWs3, isNot(contains(r'\i ')));
      expect(sliceWs3, isNot(contains('sb_secret_')));
      expect(sliceWs4, contains('on conflict (version) do update'));
      expect(sliceWs4, contains('saved_search_match'));
      expect(sliceWs4, contains('clear_recently_viewed'));
      expect(sliceWs4, contains('20261020140000_saved_search_alerts.sql'));
      expect(sliceWs4, isNot(contains(r'\i ')));
      expect(sliceWs4, isNot(contains('sb_secret_')));
      expect(sliceWs5, contains('on conflict (version) do update'));
      expect(sliceWs5, contains('roommate_lifestyle'));
      expect(sliceWs5, contains('is_premium'));
      expect(sliceWs5, contains('20261021160000_roomie_lifestyle.sql'));
      expect(sliceWs5, isNot(contains(r'\i ')));
      expect(sliceWs5, isNot(contains('sb_secret_')));

      final pending = <String>[];
      final account = <String>[];
      final discovery = <String>[];
      final owner = <String>[];
      final sliceC = <String>[];
      final explore = <String>[];
      final integrations = <String>[];
      final sliceEVersions = <String>[];
      final sliceFVersions = <String>[];
      final sliceHVersions = <String>[];
      final sliceJVersions = <String>[];
      final sliceKVersions = <String>[];
      final sliceLVersions = <String>[];
      final sliceMVersions = <String>[];
      final sliceNVersions = <String>[];
      final sliceWs2Versions = <String>[];
      final sliceWs3Versions = <String>[];
      final sliceWs4Versions = <String>[];
      final sliceWs5Versions = <String>[];
      final sliceMatchVersions = <String>[];
      final sliceHostVersions = <String>[];
      final sliceListingVersions = <String>[];
      final sliceAdvisorVersions = <String>[];
      final sliceTagsVersions = <String>[];
      for (final file in migrations) {
        final name = file.uri.pathSegments.last;
        final version = name.split('_').first;
        final body = file.readAsStringSync().trim();
        expect(body, isNotEmpty, reason: name);
        if (version == '20261029120000') {
          final unsave = File(
            'docs/staging_apply_UNSAVE_1029.sql',
          ).readAsStringSync();
          expect(unsave.contains(version), isTrue, reason: name);
          expect(unsave.contains(body), isTrue, reason: '$name body missing');
          expect(
            unsave.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261022120000') {
          sliceMatchVersions.add(version);
          expect(sliceMatch.contains(version), isTrue, reason: name);
          expect(
            sliceMatch.contains(body),
            isTrue,
            reason: '$name body missing',
          );
          expect(
            sliceMatch.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261022193000') {
          sliceHostVersions.add(version);
          expect(sliceHost.contains(version), isTrue, reason: name);
          expect(
            sliceHost.contains(body),
            isTrue,
            reason: '$name body missing',
          );
          expect(
            sliceHost.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261022200000') {
          sliceListingVersions.add(version);
          expect(sliceListing.contains(version), isTrue, reason: name);
          expect(
            sliceListing.contains(body),
            isTrue,
            reason: '$name body missing',
          );
          expect(
            sliceListing.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261031134015') {
          sliceAdvisorVersions.add(version);
          expect(sliceAdvisor.contains(version), isTrue, reason: name);
          expect(
            sliceAdvisor.contains(body),
            isTrue,
            reason: '$name body missing',
          );
          expect(
            sliceAdvisor.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261106160000') {
          sliceTagsVersions.add(version);
          expect(sliceTags.contains(version), isTrue, reason: name);
          expect(
            sliceTags.contains(body),
            isTrue,
            reason: '$name body missing',
          );
          expect(
            sliceTags.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261113120000' && name.contains('priority_order')) {
          final priorities = File(
            'docs/staging_apply_PRIORITIES_1113.sql',
          ).readAsStringSync();
          expect(priorities.contains(version), isTrue, reason: name);
          expect(
            priorities.contains(body),
            isTrue,
            reason: '$name body missing',
          );
          expect(
            priorities.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(
            priorities.contains('on conflict (version) do update'),
            isTrue,
          );
          expect(priorities, isNot(contains(r'\i ')));
          expect(priorities, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261113121000' && name.contains('profile_details')) {
          final profile = File(
            'docs/staging_apply_B_1113.sql',
          ).readAsStringSync();
          expect(profile.contains(version), isTrue, reason: name);
          expect(profile.contains(body), isTrue, reason: '$name body missing');
          expect(
            profile.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(profile, isNot(contains(r'\i ')));
          expect(profile, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261114120000' &&
            name.contains('auth_contact_verification')) {
          final otp = File(
            'docs/staging_apply_OTP_1114.sql',
          ).readAsStringSync();
          expect(otp.contains(version), isTrue, reason: name);
          expect(otp.contains(body), isTrue, reason: '$name body missing');
          expect(
            otp.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(otp.contains('on conflict (version) do update'), isTrue);
          expect(otp, isNot(contains(r'\i ')));
          expect(otp, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261113130000') {
          final office = File(
            'docs/staging_apply_OFFICE_1113.sql',
          ).readAsStringSync();
          expect(office.contains(version), isTrue, reason: name);
          expect(office.contains(body), isTrue, reason: '$name body missing');
          expect(
            office.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(office.contains('on conflict (version) do update'), isTrue);
          expect(office, isNot(contains(r'\i ')));
          expect(office, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261115000000') {
          final followUp = File(
            'docs/staging_apply_PUBLIC_LISTINGS_1115.sql',
          ).readAsStringSync();
          expect(followUp.contains(version), isTrue, reason: name);
          expect(followUp.contains(body), isTrue, reason: '$name body missing');
          expect(
            followUp.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(followUp.contains('on conflict (version) do update'), isTrue);
          expect(followUp, isNot(contains(r'\i ')));
          expect(followUp, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261114233000') {
          final live = File(
            'docs/staging_apply_LIVE_1115.sql',
          ).readAsStringSync();
          expect(live.contains(version), isTrue, reason: name);
          expect(live.contains(body), isTrue, reason: '$name body missing');
          expect(
            live.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(live.contains('on conflict (version) do update'), isTrue);
          expect(live, isNot(contains(r'\i ')));
          expect(live, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261114220000') {
          final partner = File(
            'docs/staging_apply_PARTNER_1114.sql',
          ).readAsStringSync();
          expect(partner.contains(version), isTrue, reason: name);
          expect(partner.contains(body), isTrue, reason: '$name body missing');
          expect(
            partner.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(partner.contains('on conflict (version) do update'), isTrue);
          expect(partner, isNot(contains(r'\i ')));
          expect(partner, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261114210000') {
          final roomie = File(
            'docs/staging_apply_FINDROOMIE_1114.sql',
          ).readAsStringSync();
          expect(roomie.contains(version), isTrue, reason: name);
          expect(roomie.contains(body), isTrue, reason: '$name body missing');
          expect(
            roomie.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(roomie.contains('on conflict (version) do update'), isTrue);
          expect(roomie, isNot(contains(r'\i ')));
          expect(roomie, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261114200000') {
          final priorities = File(
            'docs/staging_apply_PRIORITIES_HOST_1114.sql',
          ).readAsStringSync();
          expect(priorities.contains(version), isTrue, reason: name);
          expect(
            priorities.contains(body),
            isTrue,
            reason: '$name body missing',
          );
          expect(
            priorities.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(
            priorities.contains('on conflict (version) do update'),
            isTrue,
          );
          expect(priorities, isNot(contains(r'\i ')));
          expect(priorities, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261114190000') {
          final occupancy = File(
            'docs/staging_apply_OCCUPANCY_1114.sql',
          ).readAsStringSync();
          expect(occupancy.contains(version), isTrue, reason: name);
          expect(
            occupancy.contains(body),
            isTrue,
            reason: '$name body missing',
          );
          expect(
            occupancy.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(occupancy.contains('on conflict (version) do update'), isTrue);
          expect(occupancy, isNot(contains(r'\i ')));
          expect(occupancy, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261114180000') {
          final split = File(
            'docs/staging_apply_RENTSPLIT_1114.sql',
          ).readAsStringSync();
          expect(split.contains(version), isTrue, reason: name);
          expect(split.contains(body), isTrue, reason: '$name body missing');
          expect(
            split.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(split.contains('on conflict (version) do update'), isTrue);
          expect(split, isNot(contains(r'\i ')));
          expect(split, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261114170000') {
          final kyc = File(
            'docs/staging_apply_KYC_1114.sql',
          ).readAsStringSync();
          expect(kyc.contains(version), isTrue, reason: name);
          expect(kyc.contains(body), isTrue, reason: '$name body missing');
          expect(
            kyc.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(kyc.contains('on conflict (version) do update'), isTrue);
          expect(kyc, isNot(contains(r'\i ')));
          expect(kyc, isNot(contains('sb_secret_')));
          continue;
        }
        if (version == '20261111130000') {
          final chat = File(
            'docs/staging_apply_CHAT_1111.sql',
          ).readAsStringSync();
          expect(chat.contains(version), isTrue, reason: name);
          expect(chat.contains(body), isTrue, reason: '$name body missing');
          expect(
            chat.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          expect(chat.contains('on conflict (version) do update'), isTrue);
          expect(chat, isNot(contains(r'\i ')));
          expect(chat, isNot(contains('sb_secret_')));
          continue;
        }
        if (apply.contains(version)) {
          expect(
            next.contains(version),
            isFalse,
            reason: '$version is already in staging_apply.sql',
          );
          continue;
        }
        if (next.contains(version)) {
          pending.add(version);
          expect(next.contains(body), isTrue, reason: '$name body missing');
          expect(
            next.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261018130000' || version == '20261019102100') {
          sliceLVersions.add(version);
          expect(sliceL.contains(version), isTrue, reason: name);
          expect(sliceL.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceL.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261019102000') {
          sliceKVersions.add(version);
          expect(sliceK.contains(version), isTrue, reason: name);
          expect(sliceK.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceK.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261020120000') {
          sliceWs2Versions.add(version);
          expect(sliceWs2.contains(version), isTrue, reason: name);
          expect(sliceWs2.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceWs2.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261020130000') {
          sliceWs3Versions.add(version);
          expect(sliceWs3.contains(version), isTrue, reason: name);
          expect(sliceWs3.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceWs3.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261021160000') {
          sliceWs5Versions.add(version);
          expect(sliceWs5.contains(version), isTrue, reason: name);
          expect(sliceWs5.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceWs5.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261020140000') {
          sliceWs4Versions.add(version);
          expect(sliceWs4.contains(version), isTrue, reason: name);
          expect(sliceWs4.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceWs4.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261020102000') {
          sliceNVersions.add(version);
          expect(sliceN.contains(version), isTrue, reason: name);
          expect(sliceN.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceN.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version.startsWith('2026101910')) {
          sliceMVersions.add(version);
          expect(sliceM.contains(version), isTrue, reason: name);
          expect(sliceM.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceM.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261018120000' || version == '20261018120100') {
          sliceJVersions.add(version);
          expect(sliceJ.contains(version), isTrue, reason: name);
          expect(sliceJ.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceJ.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        // Exact version: 20261018130000 is the roommate migration and must not
        // be required inside this paste file.
        if (version == '20261018130100') {
          sliceKVersions.add(version);
          expect(sliceK.contains(version), isTrue, reason: name);
          expect(sliceK.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceK.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version.startsWith('2026101721')) {
          sliceHVersions.add(version);
          expect(sliceH.contains(version), isTrue, reason: name);
          expect(sliceH.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceH.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version.startsWith('2026101720')) {
          sliceFVersions.add(version);
          expect(sliceF.contains(version), isTrue, reason: name);
          expect(sliceF.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceF.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version.startsWith('2026101719')) {
          sliceEVersions.add(version);
          expect(sliceE.contains(version), isTrue, reason: name);
          expect(sliceE.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceE.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version.startsWith('2026101718')) {
          integrations.add(version);
          expect(sliceD.contains(version), isTrue, reason: name);
          expect(sliceD.contains(body), isTrue, reason: '$name body missing');
          expect(
            sliceD.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version.startsWith('2026101715')) {
          explore.add(version);
          expect(search.contains(version), isTrue, reason: name);
          expect(search.contains(body), isTrue, reason: '$name body missing');
          expect(
            search.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version.startsWith('2026101717')) {
          sliceC.add(version);
          expect(tools.contains(version), isTrue, reason: name);
          expect(tools.contains(body), isTrue, reason: '$name body missing');
          expect(
            tools.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version == '20261017130000') {
          discovery.add(version);
          expect(listings.contains(version), isTrue, reason: name);
          expect(listings.contains(body), isTrue, reason: '$name body missing');
          expect(
            listings.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        if (version.startsWith('2026101716')) {
          owner.add(version);
          expect(owners.contains(version), isTrue, reason: name);
          expect(owners.contains(body), isTrue, reason: '$name body missing');
          expect(
            owners.contains("'$version'"),
            isTrue,
            reason: '$version was not recorded',
          );
          continue;
        }
        account.add(version);
        expect(later.contains(version), isTrue, reason: name);
        expect(later.contains(body), isTrue, reason: '$name body missing');
        expect(
          later.contains("'$version'"),
          isTrue,
          reason: '$version was not recorded',
        );
      }

      expect(pending, [
        '20261016130000',
        '20261016140000',
        '20261016183000',
        '20261016190000',
      ]);
      expect(account, ['20261017120000']);
      expect(discovery, ['20261017130000']);
      expect(owner, ['20261017160000', '20261017160100']);
      expect(owners, contains('get_my_listing_stats'));
      expect(owners, contains('user_badges'));
      expect(owners, contains('listing_views'));
      expect(sliceC, ['20261017170000']);
      expect(explore, ['20261017150000']);
      expect(integrations, [
        '20261017180000',
        '20261017180100',
        '20261017180200',
        '20261017180300',
        '20261017180400',
      ]);
      expect(sliceEVersions, ['20261017190000', '20261017190100']);
      expect(sliceFVersions, ['20261017200000']);
      expect(sliceHVersions, ['20261017211500']);
      expect(sliceJVersions, ['20261018120000', '20261018120100']);
      expect(sliceKVersions, ['20261018130100', '20261019102000']);
      expect(sliceLVersions, ['20261018130000', '20261019102100']);
      expect(sliceMVersions, ['20261019101900', '20261019103000']);
      expect(sliceNVersions, ['20261020102000']);
      expect(sliceWs2Versions, ['20261020120000']);
      expect(sliceWs3Versions, ['20261020130000']);
      expect(sliceWs4Versions, ['20261020140000']);
      expect(sliceWs5Versions, ['20261021160000']);
      expect(sliceMatchVersions, ['20261022120000']);
      expect(sliceHostVersions, ['20261022193000']);
      expect(sliceListingVersions, ['20261022200000']);
      expect(sliceAdvisorVersions, ['20261031134015']);
      expect(sliceTagsVersions, ['20261106160000']);
      expect(sliceMatch, contains('on conflict (version) do nothing'));
      expect(sliceMatch, contains('compatibility_colour'));
      expect(sliceMatch, isNot(contains(r'\i ')));
      expect(sliceHost, contains('on conflict (version) do update'));
      expect(sliceHost, contains('apply_host_onboarding'));
      expect(sliceHost, isNot(contains(r'\i ')));
      expect(sliceListing, contains('on conflict (version) do nothing'));
      expect(sliceListing, contains('property_nearby'));
      expect(sliceListing, isNot(contains(r'\i ')));
      expect(sliceAdvisor, contains('on conflict (version) do update'));
      expect(sliceAdvisor, contains('set_updated_at'));
      expect(sliceAdvisor, contains('revoke'));
      expect(sliceAdvisor, isNot(contains(r'\i ')));
      expect(sliceTags, contains('on conflict (version) do update'));
      expect(sliceTags, contains('room_in_3bhk'));
      expect(sliceTags, contains('couple_lgbtq_tags_room_types'));
      expect(sliceTags, isNot(contains(r'\i ')));
      expect(next, contains('drop policy if exists listing_photos_insert'));
      expect(next, contains('drop constraint if exists notifications_type'));
      expect(
        next,
        contains('create or replace function public.notify_on_interest'),
      );
      expect(
        next,
        contains('drop trigger if exists messages_reject_suspended'),
      );
      expect(
        next,
        contains('create table if not exists public.analytics_events'),
      );
      expect(next, contains('follow-up migrations were not recorded'));
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );
}
