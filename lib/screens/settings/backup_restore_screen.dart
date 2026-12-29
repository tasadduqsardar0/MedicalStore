import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_colors.dart';
import '../../core/formatters.dart';
import '../../core/role_guard.dart';
import '../../data/firebase/firestore_service.dart';
import '../../viewmodels/billing_view_model.dart';
import '../../viewmodels/finance_view_model.dart';
import '../../viewmodels/inventory_view_model.dart';
import '../../viewmodels/prescription_view_model.dart';
import '../../viewmodels/settings_view_model.dart';
import '../../viewmodels/supplier_view_model.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final List<_BackupSnapshot> _backups = [];

  FirestoreService? _tryReadFirestore(BuildContext context) {
    try {
      return Provider.of<FirestoreService>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  int _countAllRecords(BuildContext context) {
    final inv = context.read<InventoryViewModel>();
    final bill = context.read<BillingViewModel>();
    final sup = context.read<SupplierViewModel>();
    final rx = context.read<PrescriptionViewModel>();
    final fin = context.read<FinanceViewModel>();
    final setProv = context.read<SettingsViewModel>();

    return inv.categories.length +
        inv.allMedicines.length +
        inv.allBatches.length +
        inv.adjustments.length +
        bill.sales.length +
        bill.heldBills.length +
        bill.returns.length +
        sup.allSuppliers.length +
        sup.purchaseOrders.length +
        sup.purchaseReturns.length +
        rx.doctors.length +
        rx.prescriptions.length +
        rx.controlledEntries.length +
        fin.expenses.length +
        fin.dailyClosings.length +
        setProv.staffList.length +
        setProv.activityLogs.length;
  }

  void _createNewBackup() {
    final fs = _tryReadFirestore(context);
    final now = DateTime.now();
    final name =
        'tariq_med_cloud_${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}.json';

    final jsonContent = fs?.exportFullBackupJson() ?? '{}';
    final sizeKb = (jsonContent.length / 1024).toStringAsFixed(1);
    final recordCount = _countAllRecords(context);

    setState(() {
      _backups.insert(
        0,
        _BackupSnapshot(
          filename: name,
          date: now,
          size: '$sizeKb KB',
          records: '$recordCount records',
          jsonContent: jsonContent,
        ),
      );
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cloud Firestore JSON snapshot created ($recordCount records)!'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Future<void> _copyJson(_BackupSnapshot snapshot) async {
    await Clipboard.setData(ClipboardData(text: snapshot.jsonContent));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied ${snapshot.filename} JSON to clipboard'),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  void _previewJson(_BackupSnapshot snapshot) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(snapshot.filename, style: const TextStyle(fontSize: 14)),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: SingleChildScrollView(
            child: SelectableText(
              snapshot.jsonContent,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy JSON'),
            onPressed: () {
              Navigator.pop(ctx);
              _copyJson(snapshot);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalRecords = _countAllRecords(context);

    return RoleGuard(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Cloud Backup & Data Export')),
        body: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.cloud_done_outlined,
                          color: AppColors.primary,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Export Cloud Firestore Snapshot',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Live database currently holds $totalRecords synced records across inventory, billing, purchasing, prescriptions & finance.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: const Text('Generate JSON Snapshot'),
                      onPressed: _createNewBackup,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'Generated Backup Snapshots',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),

            if (_backups.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Tap "Generate JSON Snapshot" above to export all current Cloud Firestore collections into JSON.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ..._backups.map((b) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(
                      Icons.archive_outlined,
                      color: AppColors.primaryDark,
                    ),
                    title: Text(
                      b.filename,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      '${AppFormatters.dateTime(b.date)} • ${b.size} (${b.records})',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.visibility_outlined,
                            color: AppColors.primary,
                          ),
                          tooltip: 'View JSON Snapshot',
                          onPressed: () => _previewJson(b),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy_outlined, size: 20),
                          tooltip: 'Copy JSON to Clipboard',
                          onPressed: () => _copyJson(b),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _BackupSnapshot {
  final String filename;
  final DateTime date;
  final String size;
  final String records;
  final String jsonContent;

  const _BackupSnapshot({
    required this.filename,
    required this.date,
    required this.size,
    required this.records,
    required this.jsonContent,
  });
}
