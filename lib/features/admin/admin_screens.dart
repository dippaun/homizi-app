import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/admin/admin_access.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _AdminCounts extends StatelessWidget {
  const _AdminCounts();

  Future<({int submitted, int reports})> _load() async {
    final client = Supabase.instance.client;
    var submitted = 0;
    var reports = 0;
    try {
      final roles = await client
          .from('account_roles')
          .select('user_id')
          .eq('status', 'submitted');
      submitted = roles.length;
    } on Object {
      submitted = 0;
    }
    try {
      final rows = await client.from('reports').select('id');
      reports = rows.length;
    } on Object {
      reports = 0;
    }
    return (submitted: submitted, reports: reports);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<({int submitted, int reports})>(
      future: _load(),
      builder: (context, snapshot) {
        final submitted = snapshot.data?.submitted;
        final reports = snapshot.data?.reports;
        return Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Roles to review',
                value: submitted == null ? '—' : '$submitted',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Reports',
                value: reports == null ? '—' : '$reports',
              ),
            ),
          ],
        );
      },
    );
  }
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
        return Scaffold(
          backgroundColor: HomiziColors.soft,
          appBar: AppBar(title: const Text('Admin')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const _AdminCounts(),
              const SizedBox(height: 12),
              FadeUp(
                child: RowTile(
                  title: 'People',
                  subtitle: 'Accounts with a public name',
                  leading: const IconTile(
                    icon: Icons.people_outline,
                    meaning: IconTileMeaning.people,
                    label: 'People',
                  ),
                  onTap: () => context.push(RoutePaths.adminUsers),
                ),
              ),
              const SizedBox(height: 12),
              FadeUp(
                delay: const Duration(milliseconds: 60),
                child: RowTile(
                  title: 'Review roles',
                  subtitle: 'Submitted owner, PG and broker roles',
                  leading: const IconTile(
                    icon: Icons.fact_check_outlined,
                    meaning: IconTileMeaning.safety,
                    label: 'Review roles',
                  ),
                  onTap: () => context.push(RoutePaths.adminReview),
                ),
              ),
              const SizedBox(height: 12),
              FadeUp(
                delay: const Duration(milliseconds: 120),
                child: RowTile(
                  title: 'Reports',
                  leading: const IconTile(
                    icon: Icons.flag_outlined,
                    meaning: IconTileMeaning.alerts,
                    label: 'Reports',
                  ),
                  onTap: () => context.push(RoutePaths.moderation),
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
    return Scaffold(
      backgroundColor: HomiziColors.soft,
      appBar: AppBar(title: const Text('People')),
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
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final row = rows[index];
              final name = row['public_name']?.toString().trim() ?? '';
              final city = row['current_city']?.toString().trim() ?? '';
              final roles = row['active_roles'];
              final roleLine = roles is List && roles.isNotEmpty
                  ? roles.join(', ')
                  : '';
              return RowTile(
                title: name.isEmpty ? 'Unnamed profile' : name,
                subtitle: [
                  if (city.isNotEmpty) city,
                  if (roleLine.isNotEmpty) roleLine,
                ].join(' · '),
                onTap: null,
              );
            },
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
    return Scaffold(
      backgroundColor: HomiziColors.soft,
      appBar: AppBar(title: const Text('Review roles')),
      body: _error != null
          ? Center(child: Text(_error!))
          : _rows.isEmpty
          ? const Center(child: Text('No roles waiting for review.'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final row = _rows[index];
                final role = row['role']?.toString() ?? '';
                return RowTile(
                  title: role.isEmpty ? 'Role' : role,
                  subtitle: 'Submitted',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                  onTap: null,
                );
              },
            ),
    );
  }
}
