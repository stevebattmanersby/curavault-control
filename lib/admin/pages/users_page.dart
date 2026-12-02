import 'package:curavault_admin/admin/auth/admin_rbac.dart';
import 'package:curavault_admin/admin/data/data_source_status.dart';
import 'package:curavault_admin/admin/state/admin_store.dart';
import 'package:curavault_admin/admin/utils/formatters.dart';
import 'package:curavault_admin/admin/widgets/admin_layout.dart';
import 'package:curavault_admin/admin/pages/widgets/admin_owner_data_source_panel.dart';
import 'package:curavault_admin/theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  late final TextEditingController _searchController;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _searchController =
        TextEditingController(text: context.read<AdminStore>().userQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_searching) return;
    setState(() => _searching = true);
    try {
      await context.read<AdminStore>().setUserQuery(_searchController.text);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdminStore>();
    final cs = Theme.of(context).colorScheme;
    final users = store.users;
    final canEmail = _canShowEmail(context);

    return AdminPageScaffold(
      title: 'Users',
      subtitle:
          'Find an account within available summaries. Results are limited to 50.',
      actions: [
        AdminDataSourceBadge(
            status: store.dataSource(AdminDataSourceKey.users)),
        const SizedBox(width: AppSpacing.sm),
        IconButton(
          onPressed: store.isLoading || _searching ? null : _search,
          icon: Icon(Icons.refresh, color: cs.onSurface),
          tooltip: 'Refresh',
          splashColor: Colors.transparent,
          highlightColor: cs.primary.withValues(alpha: 0.06),
          hoverColor: cs.primary.withValues(alpha: 0.06),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: 360,
          child: TextField(
            controller: _searchController,
            onSubmitted: (_) => _search(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search by user ID${canEmail ? ' or email' : ''}',
              prefixIcon: Icon(Icons.search, color: cs.onSurfaceVariant),
              suffixIcon: IconButton(
                tooltip: 'Search account summaries',
                onPressed: _searching ? null : _search,
                icon: const Icon(Icons.arrow_forward),
              ),
              filled: true,
              fillColor: cs.surfaceContainerHighest,
              border: OutlineInputBorder(
                  borderSide: BorderSide.none,
                  borderRadius: BorderRadius.circular(AppRadius.lg)),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: AppSpacing.md),
            ),
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminOwnerDataSourcePanel(
              store: store,
              dataSourceKey: AdminDataSourceKey.users,
              title: 'Users'),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: Builder(
              builder: (context) {
                if (_searching) {
                  return const Center(child: CircularProgressIndicator());
                }
                final status = store.dataSource(AdminDataSourceKey.users);
                if (status.kind == AdminDataSourceKind.notInstrumented) {
                  return const AdminNotInstrumentedPanel();
                }
                if (status.kind == AdminDataSourceKind.error) {
                  return Center(
                      child: Text(
                          status.safeErrorMessage ?? 'Failed to load users.',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: cs.onSurfaceVariant)));
                }
                if (users.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 56),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_alt_outlined,
                              size: 44, color: cs.onSurfaceVariant),
                          const SizedBox(height: AppSpacing.sm),
                          Text('No matching account summary.',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                              'Check the identifier or try a different search.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                  );
                }

                return AdminCard(
                  expandChild: true,
                  header: Row(
                    children: [
                      Text('User summaries',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Text('${users.length} results',
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ),
                  child: AdminScrollableTable(
                    minWidth: canEmail ? 1160 : 980,
                    child: DataTable(
                      headingTextStyle: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontWeight: FontWeight.w700),
                      dataTextStyle: Theme.of(context).textTheme.labelLarge,
                      columns: [
                        const DataColumn(label: Text('User ID')),
                        if (canEmail) const DataColumn(label: Text('Email')),
                        const DataColumn(label: Text('Last active')),
                        const DataColumn(
                            label: Text('Profiles'), numeric: true),
                        const DataColumn(label: Text('Records'), numeric: true),
                        const DataColumn(label: Text('Docs'), numeric: true),
                        const DataColumn(label: Text('Appts'), numeric: true),
                        const DataColumn(label: Text('Meds'), numeric: true),
                        const DataColumn(label: Text('Vax'), numeric: true),
                      ],
                      rows: [
                        for (final u in users)
                          DataRow(
                            onSelectChanged: (_) =>
                                context.go('/users/${u.userId}'),
                            cells: [
                              DataCell(SelectableText(u.userId)),
                              if (canEmail) DataCell(Text(u.email ?? '—')),
                              DataCell(
                                  Text(formatDateTimeShort(u.lastActiveAt))),
                              DataCell(Text(formatCompactInt(u.profileCount))),
                              DataCell(Text(formatCompactInt(u.recordCount))),
                              DataCell(Text(formatCompactInt(u.documentCount))),
                              DataCell(
                                  Text(formatCompactInt(u.appointmentCount))),
                              DataCell(
                                  Text(formatCompactInt(u.medicationCount))),
                              DataCell(
                                  Text(formatCompactInt(u.vaccinationCount))),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static bool _canShowEmail(BuildContext context) {
    final role = context.read<AdminStore>().currentAdmin?.role;
    if (role == null) return false;
    return AdminRbac.canViewUserEmail(role);
  }
}
