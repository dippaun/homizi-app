import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/session/log_out.dart';
import 'package:homizi/ui/kit/kit.dart';

/// One profile layout for the signed-in person and for someone else.
///
/// Empty strings and nulls are omitted. Nothing here is a sample answer.
class ProfileDeepPage extends StatelessWidget {
  const ProfileDeepPage({
    required this.own,
    required this.name,
    this.occupation = '',
    this.city = '',
    this.office = '',
    this.photoRef,
    this.photoBytes,
    this.idVerified = false,
    this.phoneOnFile = false,
    this.emailOnFile = false,
    this.numberPrivate = false,
    this.role = 'tenant',
    this.brokerAdded = false,
    this.percent,
    this.gaps = const [],
    this.onAnswer,
    this.budgetMin,
    this.budgetMax,
    this.moveIn = '',
    this.commute = '',
    this.homeType = '',
    this.areas = '',
    this.homes = const [],
    this.life = const [],
    this.quote = '',
    this.ageLabel = '',
    this.moving = '',
    this.budgetLabel = '',
    this.matches = 0,
    this.saved = 0,
    this.views = 0,
    this.inquiries = 0,
    this.seeingPublic = false,
    this.onSeePublic,
    this.onEdit,
    this.onBell,
    this.onRole,
    this.onListHome,
    this.onDashboard,
    this.onMenu,
    this.onLike,
    this.onSkip,
    this.onMessage,
    this.matched = false,
    this.fitPercent,
    this.error,
    super.key,
  });

  final bool own;
  final String name;
  final String occupation;
  final String city;
  final String office;
  final String? photoRef;
  final Uint8List? photoBytes;
  final bool idVerified;
  final bool phoneOnFile;
  final bool emailOnFile;
  final bool numberPrivate;
  final String role;
  final bool brokerAdded;
  final int? percent;
  final List<String> gaps;
  final VoidCallback? onAnswer;
  final int? budgetMin;
  final int? budgetMax;
  final String moveIn;
  final String commute;
  final String homeType;
  final String areas;
  final List<OwnerListing> homes;
  final List<String> life;
  final String quote;
  final String ageLabel;
  final String moving;
  final String budgetLabel;
  final int matches;
  final int saved;
  final int views;
  final int inquiries;
  final bool seeingPublic;
  final ValueChanged<bool>? onSeePublic;
  final VoidCallback? onEdit;
  final VoidCallback? onBell;
  final ValueChanged<String>? onRole;
  final VoidCallback? onListHome;
  final VoidCallback? onDashboard;
  final void Function(String id)? onMenu;
  final VoidCallback? onLike;
  final VoidCallback? onSkip;
  final VoidCallback? onMessage;
  final bool matched;
  final int? fitPercent;
  final String? error;

  @override
  Widget build(BuildContext context) {
    if (!own || seeingPublic) {
      return _public(context, preview: own && seeingPublic);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if ((error ?? '').trim().isNotEmpty)
          Text(error!, key: const Key('profile-me-error')),
        _titleBar(context),
        const SizedBox(height: 12),
        _toggle(context, public: false),
        const SizedBox(height: 12),
        _identity(context),
        if (_chips.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: _chips),
        ],
        const SizedBox(height: 16),
        _roleTabs(context),
        if (percent != null && gaps.isNotEmpty) ...[
          const SizedBox(height: 14),
          _ringCard(context),
        ],
        const SizedBox(height: 14),
        _roleSection(context),
        if (life.isNotEmpty || quote.trim().isNotEmpty) ...[
          const SizedBox(height: 14),
          _life(context),
        ],
        const SizedBox(height: 14),
        _stats(context),
        const SizedBox(height: 8),
        _menu(context),
        const SizedBox(height: 8),
        const LogOutButton(),
      ],
    );
  }

  Widget preview(BuildContext context) => _public(context, preview: true);

  Widget _public(BuildContext context, {required bool preview}) {
    final line = [
      if (moving.trim().isNotEmpty) moving.trim(),
      if (budgetLabel.trim().isNotEmpty) budgetLabel.trim(),
      if (office.trim().isNotEmpty) 'Office in ${office.trim()}',
    ].join(' · ');
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (own) ...[
          _titleBar(context),
          const SizedBox(height: 12),
          _toggle(context, public: true),
          const SizedBox(height: 12),
        ],
        Text(
          homiziText(context, 'This is how flatmates and owners see you.'),
          style: handoffLabel,
        ),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            color: HomiziColors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: HomiziColors.line),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                PersonPhoto(
                  name: name,
                  photoRef: photoRef,
                  bytes: photoBytes,
                  diameter: 96,
                ),
                const SizedBox(height: 10),
                Text(
                  [
                    name,
                    if (ageLabel.trim().isNotEmpty) ageLabel.trim(),
                  ].join(', '),
                  style: handoffTitle.copyWith(fontSize: 22),
                ),
                if (fitPercent != null)
                  Text(
                    homiziText(context, '$fitPercent% Fit with you'),
                    style: handoffLabel,
                  ),
                if (idVerified)
                  const HandoffPill(
                    label: 'Verified',
                    tone: HandoffTone.success,
                  ),
                if (matched)
                  const HandoffPill(
                    label: 'Matched',
                    tone: HandoffTone.roommate,
                  ),
                if (line.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(line, textAlign: TextAlign.center, style: handoffBody),
                ],
                if (life.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final chip in life) HandoffPill(label: chip),
                    ],
                  ),
                ],
                if (quote.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    '“${quote.trim()}”',
                    textAlign: TextAlign.center,
                    style: handoffBody,
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  homiziText(
                    context,
                    'Phone and email stay hidden until you agree.',
                  ),
                  textAlign: TextAlign.center,
                  style: handoffLabel,
                ),
              ],
            ),
          ),
        ),
        if (role == 'owner' && homes.isNotEmpty) ...[
          const SizedBox(height: 14),
          _homes(context, editable: false),
        ],
        const SizedBox(height: 14),
        if (preview)
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: null,
                      child: Text(homiziText(context, 'Skip')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: null,
                      child: Text(homiziText(context, 'Like')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                homiziText(
                  context,
                  'Buttons are shown as others see them. They do nothing here.',
                ),
                textAlign: TextAlign.center,
                style: handoffLabel,
              ),
              if (onEdit != null)
                TextButton(
                  onPressed: onEdit,
                  child: Text(homiziText(context, 'Edit what others see')),
                ),
            ],
          )
        else
          Row(
            children: [
              if (onSkip != null)
                Expanded(
                  child: OutlinedButton(
                    onPressed: onSkip,
                    child: Text(homiziText(context, 'Skip')),
                  ),
                ),
              if (onLike != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: onLike,
                    child: Text(homiziText(context, 'Like')),
                  ),
                ),
              ],
              if (onMessage != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: onMessage,
                    child: Text(homiziText(context, 'Message')),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }

  Widget _titleBar(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            homiziText(context, 'Profile'),
            style: handoffTitle.copyWith(fontSize: 22),
          ),
        ),
        if (onBell != null)
          IconButton(
            key: const Key('profile-me-bell'),
            tooltip: homiziText(context, 'Notifications'),
            onPressed: onBell,
            icon: const Icon(Icons.notifications_none),
          ),
        if (onEdit != null)
          FilledButton(
            key: const Key('profile-edit'),
            style: FilledButton.styleFrom(
              backgroundColor: HomiziColors.ink,
              foregroundColor: HomiziColors.white,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            onPressed: onEdit,
            child: Text(homiziText(context, 'Edit')),
          ),
      ],
    );
  }

  Widget _toggle(BuildContext context, {required bool public}) {
    Widget side(String label, bool selected, VoidCallback? onTap) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? HomiziColors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                homiziText(context, label),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? HomiziColors.ink : HomiziColors.muted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.line,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            side(
              'My profile',
              !public,
              onSeePublic == null ? null : () => onSeePublic!(false),
            ),
            side(
              'How others see me',
              public,
              onSeePublic == null ? null : () => onSeePublic!(true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _identity(BuildContext context) {
    final meta = [
      if (occupation.trim().isNotEmpty) occupation.trim(),
      if (city.trim().isNotEmpty) city.trim(),
      if (office.trim().isNotEmpty) office.trim(),
    ].join(' · ');
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            PersonPhoto(
              name: name,
              photoRef: photoRef,
              bytes: photoBytes,
              diameter: 88,
            ),
            if (idVerified)
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: HomiziColors.success,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(Icons.check, size: 14, color: HomiziColors.white),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(name, style: handoffTitle.copyWith(fontSize: 22)),
        if (meta.isNotEmpty)
          Text(meta, textAlign: TextAlign.center, style: handoffLabel),
      ],
    );
  }

  List<Widget> get _chips => [
    if (idVerified)
      const HandoffPill(label: 'ID verified', tone: HandoffTone.success),
    if (phoneOnFile) const HandoffPill(label: 'Phone'),
    if (emailOnFile) const HandoffPill(label: 'Email'),
    if (numberPrivate)
      const HandoffPill(label: 'Number private', tone: HandoffTone.roommate),
  ];

  Widget _roleTabs(BuildContext context) {
    Widget tab(String id, String label) {
      final selected = role == id;
      return Expanded(
        child: GestureDetector(
          onTap: onRole == null ? null : () => onRole!(id),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: HomiziColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? HomiziColors.primary : HomiziColors.line,
                width: selected ? 2 : 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                homiziText(context, label),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      );
    }

    final helper = switch (role) {
      'owner' => 'Showing your owner details. Tap another role to switch.',
      'broker' =>
        brokerAdded
            ? 'Showing your broker details. Tap another role to switch.'
            : 'You have not added broker yet. It only takes the questions you have not answered.',
      _ => 'Showing your tenant details. Tap another role to switch.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'I USE HOMIZI AS'),
          style: handoffLabel.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            tab('tenant', 'Tenant'),
            const SizedBox(width: 8),
            tab('owner', 'Owner'),
            const SizedBox(width: 8),
            tab('broker', 'Broker'),
          ],
        ),
        const SizedBox(height: 8),
        Text(homiziText(context, helper), style: handoffLabel),
      ],
    );
  }

  Widget _ringCard(BuildContext context) {
    final value = (percent ?? 0).clamp(0, 100);
    return HandoffSection(
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(
              alignment: Alignment.center,
              children: [
                HandoffRing(progress: value / 100, size: 64),
                Text('$value%', style: handoffTitle.copyWith(fontSize: 16)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(
                    context,
                    '${gaps.length} answers make your matches sharper',
                  ),
                  style: handoffBody.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  homiziText(context, 'Complete profiles get 3× more replies'),
                  style: handoffLabel,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final gap in gaps.take(4))
                      ActionChip(
                        label: Text(homiziText(context, gap)),
                        onPressed: onAnswer,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _roleSection(BuildContext context) {
    return switch (role) {
      'owner' => _homes(context, editable: true),
      'broker' =>
        brokerAdded
            ? _noteCard(context, 'Your broker profile is on this account.')
            : _addBroker(context),
      _ => _move(context),
    };
  }

  Widget _move(BuildContext context) {
    final tiles = <(String, String)>[
      if (moveIn.trim().isNotEmpty) ('Move-in', moveIn.trim()),
      if (commute.trim().isNotEmpty) ('Commute', commute.trim()),
      if (homeType.trim().isNotEmpty) ('Type', homeType.trim()),
      if (areas.trim().isNotEmpty) ('Areas', areas.trim()),
    ];
    final hasBudget = budgetMin != null || budgetMax != null;
    if (!hasBudget && tiles.isEmpty && onEdit == null) {
      return const SizedBox.shrink();
    }
    return HandoffSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('My move', style: handoffSectionTitle),
              ),
              if (onEdit != null)
                TextButton(
                  onPressed: onEdit,
                  child: Text(homiziText(context, 'Edit')),
                ),
            ],
          ),
          if (hasBudget) ...[
            Text(
              _budgetLine(),
              style: handoffBody.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const LinearProgressIndicator(minHeight: 6),
          ],
          if (tiles.isNotEmpty) ...[
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.4,
              children: [
                for (final tile in tiles)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: HomiziColors.soft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tile.$1, style: handoffLabel),
                          Text(
                            tile.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: handoffBody.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _budgetLine() {
    if (budgetMin != null && budgetMax != null) {
      return '${formatInr(budgetMin!)}–${formatInr(budgetMax!)} / month';
    }
    if (budgetMax != null) {
      return 'Up to ${formatInr(budgetMax!)} / month';
    }
    return 'From ${formatInr(budgetMin!)} / month';
  }

  Widget _homes(BuildContext context, {required bool editable}) {
    return HandoffSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('My homes', style: handoffSectionTitle),
              ),
              if (editable && onDashboard != null)
                TextButton(
                  onPressed: onDashboard,
                  child: Text(homiziText(context, 'Dashboard')),
                ),
            ],
          ),
          for (final home in homes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(home.title.isEmpty ? home.place : home.title),
              subtitle: Text(
                [
                  if (home.place.trim().isNotEmpty && home.place != ', ')
                    home.place,
                  if (home.views > 0) '${home.views} views',
                  if (home.interests > 0) '${home.interests} interested',
                ].where((part) => part.trim().isNotEmpty).join(' · '),
              ),
              trailing: HandoffPill(
                label: home.chip == 'live' ? 'Live' : home.chip,
                tone: home.chip == 'live'
                    ? HandoffTone.success
                    : HandoffTone.neutral,
              ),
            ),
          if (editable && onListHome != null)
            OutlinedButton(
              onPressed: onListHome,
              child: Text(homiziText(context, '+ List another home')),
            ),
        ],
      ),
    );
  }

  Widget _addBroker(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HomiziColors.line, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              homiziText(context, 'Add broker to your profile'),
              style: handoffTitle.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(
                context,
                'Your name, photo and ID are already done. About 2 minutes.',
              ),
              textAlign: TextAlign.center,
              style: handoffLabel,
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: onRole == null ? null : () => onRole!('broker-start'),
              child: Text(homiziText(context, 'Start')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _noteCard(BuildContext context, String text) {
    return HandoffSection(child: Text(homiziText(context, text)));
  }

  Widget _life(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('How I live', style: handoffSectionTitle),
        if (life.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final chip in life) HandoffPill(label: chip)],
          ),
        ],
        if (quote.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('My ideal flatmate', style: handoffLabel),
          Text('“${quote.trim()}”', style: handoffBody),
        ],
      ],
    );
  }

  Widget _stats(BuildContext context) {
    Widget tile(String label, int value) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HomiziColors.line),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$value', style: handoffTitle.copyWith(fontSize: 22)),
              Text(label, style: handoffLabel),
            ],
          ),
        ),
      );
    }

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.2,
      children: [
        tile('Matches', matches),
        tile('Saved homes', saved),
        tile('Profile views', views),
        tile('Inquiries', inquiries),
      ],
    );
  }

  Widget _menu(BuildContext context) {
    final rows = <(String, String, String, IconData)>[
      (
        'answers',
        'My answers',
        'Lifestyle, budget, office',
        Icons.person_outline,
      ),
      ('visits', 'Visits', '', Icons.event_outlined),
      ('saved', 'Saved searches', '', Icons.bookmark_outline),
      (
        'tools',
        'Tools',
        'Agreement, deposit, rent split',
        Icons.build_outlined,
      ),
      (
        'privacy',
        'Privacy and contact',
        'Number shared only after you agree',
        Icons.lock_outline,
      ),
      (
        'help',
        'Help and safety',
        'Report, block, support',
        Icons.shield_outlined,
      ),
    ];
    return HandoffSection(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            HandoffRow(
              title: rows[i].$2,
              subtitle: rows[i].$3.isEmpty ? null : rows[i].$3,
              leading: IconTile(
                icon: rows[i].$4,
                label: rows[i].$2,
                meaning: IconTileMeaning.home,
              ),
              divider: i < rows.length - 1,
              onTap: onMenu == null ? null : () => onMenu!(rows[i].$1),
            ),
        ],
      ),
    );
  }
}
