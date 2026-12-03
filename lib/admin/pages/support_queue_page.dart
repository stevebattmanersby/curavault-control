import 'package:curavault_admin/admin/data/data_source_status.dart';
import 'package:curavault_admin/admin/data/models/admin_models.dart';
import 'package:curavault_admin/admin/state/admin_store.dart';
import 'package:curavault_admin/admin/utils/formatters.dart';
import 'package:curavault_admin/admin/widgets/admin_layout.dart';
import 'package:curavault_admin/admin/pages/widgets/admin_owner_data_source_panel.dart';
import 'package:curavault_admin/theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class SupportQueuePage extends StatefulWidget {
  const SupportQueuePage({super.key});

  @override
  State<SupportQueuePage> createState() => _SupportQueuePageState();
}

class _SupportQueuePageState extends State<SupportQueuePage> {
  final _referenceController = TextEditingController();

  @override
  void dispose() {
    _referenceController.dispose();
    super.dispose();
  }

  bool _refreshing = false;

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await context.read<AdminStore>().refreshSupportQueue();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdminStore>();
    final status = store.dataSource(AdminDataSourceKey.support);
    final fetched = store.supportSessions;
    final reference = _referenceController.text.trim();
    final sessions = fetched.where((session) {
      return reference.isEmpty ||
          session.supportSessionId == reference ||
          session.ticketReference == reference;
    }).toList();

    return AdminPageScaffold(
      title: 'Support',
      subtitle: 'Review recent support sessions and their case references.',
      actions: [
        AdminDataSourceBadge(status: status),
        OutlinedButton.icon(
          onPressed: _refreshing ? null : _refresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh queue'),
        ),
        TextButton.icon(
          onPressed: () => context.go('/support/diagnostics'),
          icon: const Icon(Icons.rule),
          label: const Text('Diagnostics'),
        ),
      ],
      child: ListView(
        children: [
          AdminOwnerDataSourcePanel(
            store: store,
            dataSourceKey: AdminDataSourceKey.support,
            title: 'Support',
          ),
          const SizedBox(height: AppSpacing.md),
          const AdminCard(
            header: Text('Manual case intake'),
            child: Text(
              'Case creation and lifecycle changes are unavailable in Control. '
              'Use the approved support process and keep email, message text, '
              'attachments and health information out of case references. '
              'If the case is outside this queue window, use the approved support '
              'record instead. Send suspected security incidents through the '
              'approved internal incident channel.',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_refreshing)
            const LinearProgressIndicator(semanticsLabel: 'Refreshing queue')
          else if (status.kind == AdminDataSourceKind.notInstrumented)
            const AdminNotInstrumentedPanel()
          else if (status.kind == AdminDataSourceKind.error)
            const AdminCard(child: Text('Unable to load the support queue.'))
          else
            AdminCard(
              header: const Text('Recent support sessions'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _referenceController,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Exact session ID or case reference',
                      helperText: 'Searches only the fetched queue window.',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    fetched.isEmpty
                        ? 'No sessions returned in the fetched window.'
                        : 'Showing ${sessions.length} of ${fetched.length} fetched sessions.',
                  ),
                  if (fetched.isNotEmpty && sessions.isEmpty)
                    const Text('No matching sessions in the fetched window.'),
                  if (sessions.isNotEmpty)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Case reference')),
                          DataColumn(label: Text('Session ID')),
                          DataColumn(label: Text('Status')),
                          DataColumn(label: Text('Created')),
                          DataColumn(label: Text('Last updated')),
                          DataColumn(label: Text('Open session')),
                        ],
                        rows: [
                          for (final session in sessions)
                            DataRow(cells: [
                              DataCell(SelectableText(
                                session.ticketReference ?? 'Unavailable',
                              )),
                              DataCell(
                                  SelectableText(session.supportSessionId)),
                              DataCell(Text(session.status ==
                                          SupportSessionStatus.active &&
                                      status.kind == AdminDataSourceKind.live
                                  ? 'Open'
                                  : session.status ==
                                              SupportSessionStatus.pending &&
                                          status.kind ==
                                              AdminDataSourceKind.live
                                      ? 'Unverified'
                                      : session.status.label)),
                              DataCell(
                                  Text(formatDateTimeShort(session.createdAt))),
                              DataCell(
                                  Text(formatDateTimeShort(session.updatedAt))),
                              DataCell(TextButton(
                                onPressed: session.supportSessionId.isEmpty
                                    ? null
                                    : () => context.push(
                                        '/support/${Uri.encodeComponent(session.supportSessionId)}'),
                                child: const Text('View'),
                              )),
                            ]),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
