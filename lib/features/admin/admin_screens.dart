import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/admin/admin_access.dart';
import 'package:homizi/features/admin/admin_overview.dart';
import 'package:homizi/features/admin/admin_preview.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Stat {
  const _Stat(this.key, this.label, this.icon, this.meaning, [this.path]);

  final String key;
  final String label;
  final IconData icon;
  final IconTileMeaning meaning;
  final String? path;
}

const _stats = [
  _Stat(
    'people',
    'People',
    Icons.people_outline,
    IconTileMeaning.people,
    RoutePaths.adminUsers,
  ),
  _Stat('listings', 'Live listings', Icons.home_outlined, IconTileMeaning.home),
  _Stat(
    'roommates',
    'Roommate posts',
    Icons.people_alt_outlined,
    IconTileMeaning.people,
  ),
  _Stat(
    'requirements',
    'Tenant needs',
    Icons.search_outlined,
    IconTileMeaning.home,
  ),
  _Stat('likes', 'Likes', Icons.favorite_border, IconTileMeaning.alerts),
  _Stat('matches', 'Matches', Icons.handshake_outlined, IconTileMeaning.people),
  _Stat(
    'reports',
    'Open reports',
    Icons.flag_outlined,
    IconTileMeaning.alerts,
    RoutePaths.moderation,
  ),
  _Stat(
    'kyc_pending',
    'KYC pending',
    Icons.badge_outlined,
    IconTileMeaning.safety,
  ),
  _Stat(
    'premium',
    'Premium',
    Icons.workspace_premium_outlined,
    IconTileMeaning.money,
  ),
  _Stat(
    'roles_to_review',
    'Roles to review',
    Icons.fact_check_outlined,
    IconTileMeaning.safety,
    RoutePaths.adminReview,
  ),
  _Stat(
    'official_posts',
    'HOMIZI posts',
    Icons.campaign_outlined,
    IconTileMeaning.alerts,
    RoutePaths.adminPost,
  ),
];

class _AdminCounts extends ConsumerWidget {
  const _AdminCounts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(adminOverviewProvider).asData?.value;
    return Column(
      key: const Key('admin-overview'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Everything at once', style: handoffSectionTitle),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final stat in _stats)
                  SizedBox(
                    width: width,
                    child: InkWell(
                      key: Key('admin-stat-${stat.key}'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: stat.path == null
                          ? null
                          : () => context.push(stat.path!),
                      child: HandoffStat(
                        value: overview?[stat.key] == null
                            ? '—'
                            : '${overview![stat.key]}',
                        label: stat.label,
                        meaning: stat.meaning,
                        icon: stat.icon,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (overview != null && !overview.complete) ...[
          const SizedBox(height: 8),
          const Text(
            'Some counts show only what this account can read until the admin '
            'database update is applied.',
            key: Key('admin-overview-partial'),
            style: handoffLabel,
          ),
        ],
      ],
    );
  }
}

class _ViewAs extends ConsumerWidget {
  const _ViewAs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(adminPreviewProvider);
    return Column(
      key: const Key('admin-view-as'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('View the app as', style: handoffSectionTitle),
        const SizedBox(height: 4),
        const Text(
          'Opens Home as that role on this phone. Nothing is saved and no '
          'registration starts.',
          style: handoffLabel,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final role in AdminViewRole.values)
              ChoiceChip(
                key: Key('admin-view-as-${role.name}'),
                avatar: Icon(role.icon, size: 18, color: HomiziColors.ink),
                label: Text(role.label),
                selected: preview?.role == role,
                selectedColor: HomiziColors.accentWash,
                labelStyle: const TextStyle(color: HomiziColors.ink),
                onSelected: (_) {
                  ref.read(adminPreviewProvider.notifier).start(role);
                  context.go(RoutePaths.home);
                },
              ),
          ],
        ),
        if (preview != null)
          TextButton(
            key: const Key('admin-view-as-stop'),
            onPressed: () => ref.read(adminPreviewProvider.notifier).stop(),
            child: Text('Stop viewing as ${preview.role.label}'),
          ),
      ],
    );
  }
}

class _StaffHeader extends StatelessWidget {
  const _StaffHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 18,
        16,
        20,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [HomiziColors.inkSoft, HomiziColors.ink],
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTheme(
            data: IconThemeData(color: HomiziColors.white),
            child: HomiziBackButton(),
          ),
          Text(
            'Staff',
            style: TextStyle(color: HomiziColors.white, fontSize: 13),
          ),
          Text(
            'Admin home',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              color: HomiziColors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _personRow(Map<String, dynamic> row, bool last) {
  final name = row['public_name']?.toString().trim() ?? '';
  final city = row['current_city']?.toString().trim() ?? '';
  final roles = row['active_roles'];
  final roleLine = roles is List && roles.isNotEmpty ? roles.join(', ') : '';
  return HandoffRow(
    title: name.isEmpty ? 'Unnamed profile' : name,
    subtitle: [
      if (roleLine.isNotEmpty) roleLine,
      if (city.isNotEmpty) city,
    ].join(' · '),
    divider: !last,
  );
}

class AdminDenied extends StatelessWidget {
  const AdminDenied({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: HomiziColors.soft,
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: InfoNote(text: 'Admin tools are only for staff.'),
        ),
      ),
    );
  }
}

class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(adminAccessProvider);
    return access.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => const AdminDenied(),
      data: (allowed) {
        if (!allowed) {
          return const AdminDenied();
        }
        return HandoffScaffold(
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              const _StaffHeader(),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: _AdminCounts(),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: _ViewAs(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Run the app', style: handoffSectionTitle),
                    const SizedBox(height: 10),
                    HandoffSection(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          HandoffRow(
                            key: const Key('admin-post-row'),
                            title: 'Post as HOMIZI',
                            subtitle: 'Pinned for everyone, every city',
                            leading: const IconTile(
                              icon: Icons.campaign_outlined,
                              meaning: IconTileMeaning.alerts,
                              label: 'Post as HOMIZI',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push(RoutePaths.adminPost),
                          ),
                          HandoffRow(
                            title: 'People',
                            subtitle: 'Tenants, owners, PGs, brokers',
                            leading: const IconTile(
                              icon: Icons.people_outline,
                              meaning: IconTileMeaning.people,
                              label: 'People',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push(RoutePaths.adminUsers),
                          ),
                          HandoffRow(
                            title: 'Review roles',
                            subtitle: 'Submitted owner, PG and broker roles',
                            leading: const IconTile(
                              icon: Icons.fact_check_outlined,
                              meaning: IconTileMeaning.safety,
                              label: 'Review roles',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push(RoutePaths.adminReview),
                          ),
                          HandoffRow(
                            title: 'Reports',
                            subtitle: 'Open reports from members',
                            leading: const IconTile(
                              icon: Icons.flag_outlined,
                              meaning: IconTileMeaning.alerts,
                              label: 'Reports',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            divider: false,
                            onTap: () => context.push(RoutePaths.moderation),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AdminUsersScreen extends ConsumerWidget {
  const AdminUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(adminAccessProvider);
    return access.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => const AdminDenied(),
      data: (allowed) => allowed ? const _PeopleList() : const AdminDenied(),
    );
  }
}

class _PeopleList extends StatelessWidget {
  const _PeopleList();

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client
        .from('member_profile')
        .select('user_id, public_name, current_city, active_roles')
        .limit(50);
    return [for (final row in rows) Map<String, dynamic>.from(row)];
  }

  @override
  Widget build(BuildContext context) {
    return HandoffScaffold(
      bar: const HandoffBar(title: 'People', leading: HomiziBackButton()),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _load(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snapshot.data ?? const [];
          if (rows.isEmpty) {
            return const Center(child: Text('No public profiles yet.'));
          }
          return HandoffPage(
            children: [
              const HandoffBanner(
                tone: HandoffTone.roommate,
                icon: Icons.lock_outline,
                text:
                    'Phone numbers stay hidden here. Open a profile only when you need them, and it is logged.',
              ),
              HandoffSection(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var index = 0; index < rows.length; index++)
                      _personRow(rows[index], index == rows.length - 1),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AdminReviewScreen extends ConsumerStatefulWidget {
  const AdminReviewScreen({super.key});

  @override
  ConsumerState<AdminReviewScreen> createState() => _AdminReviewScreenState();
}

class _AdminReviewScreenState extends ConsumerState<AdminReviewScreen> {
  var _loading = true;
  var _allowed = false;
  List<Map<String, dynamic>> _rows = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final allowed = await ref.read(adminAccessProvider.future);
    if (!allowed) {
      if (mounted) {
        setState(() {
          _allowed = false;
          _loading = false;
        });
      }
      return;
    }
    try {
      final rows = await Supabase.instance.client
          .from('account_roles')
          .select('user_id, role, status')
          .eq('status', 'submitted');
      if (!mounted) {
        return;
      }
      setState(() {
        _allowed = true;
        _rows = [for (final row in rows) Map<String, dynamic>.from(row)];
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _allowed = true;
        _loading = false;
        _error = '$error';
      });
    }
  }

  Future<void> _review(Map<String, dynamic> row, bool approve) async {
    try {
      await Supabase.instance.client.rpc<void>(
        'staff_review_role',
        params: {
          'p_user': row['user_id'],
          'p_role': row['role'],
          'p_approve': approve,
          'p_reason': approve ? null : 'Not approved',
        },
      );
      if (!mounted) {
        return;
      }
      showHomiziToast(context, approve ? 'Role approved.' : 'Role rejected.');
      await _load();
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      showHomiziToast(context, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_allowed) {
      return const AdminDenied();
    }
    return HandoffScaffold(
      bar: HandoffBar(
        title: 'Review queue',
        leading: const HomiziBackButton(),
        trailing: _rows.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(
                  '${_rows.length} waiting',
                  style: handoffLabel.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
      ),
      body: _error != null
          ? Center(child: Text(_error!))
          : _rows.isEmpty
          ? const Center(child: Text('No roles waiting for review.'))
          : HandoffPage(
              children: [
                const HandoffBanner(
                  tone: HandoffTone.success,
                  icon: Icons.verified_outlined,
                  text:
                      'Approving makes the role visible for matching right away.',
                ),
                for (final row in _rows)
                  HandoffSection(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (row['role']?.toString() ?? '').isEmpty
                                    ? 'Role'
                                    : row['role'].toString(),
                                style: handoffBody.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Text('Submitted', style: handoffLabel),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Reject',
                          onPressed: () => _review(row, false),
                          icon: const Icon(Icons.close),
                        ),
                        IconButton(
                          tooltip: 'Approve',
                          onPressed: () => _review(row, true),
                          icon: const Icon(Icons.check),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
