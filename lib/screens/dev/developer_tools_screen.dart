import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_colors.dart';
import '../../core/role_guard.dart';
import '../../data/firebase/firestore_collections.dart';
import '../../data/firebase/firestore_service.dart';
import '../../data/models/user_model.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/billing_view_model.dart';
import '../../viewmodels/finance_view_model.dart';
import '../../viewmodels/inventory_view_model.dart';
import '../../viewmodels/prescription_view_model.dart';
import '../../viewmodels/settings_view_model.dart';
import '../../viewmodels/supplier_view_model.dart';

class DeveloperToolsScreen extends StatelessWidget {
  const DeveloperToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RoleGuard(
      allowRealOwner: true,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Developer & Testing Tools')),
        body: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            // Notice
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.developer_mode, color: AppColors.primaryDark),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Testing console: Switch roles dynamically to verify UI visibility rules, and load or reset realistic pharmacy demo data.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Role Switcher Card
            Consumer<AuthViewModel>(
              builder: (context, auth, _) {
                final currentRole = auth.effectiveRole ?? UserRole.owner;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Active User Role Switcher',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Test how the app behaves when logged in as Owner vs Staff. Staff cannot see Purchasing, Finance, Reports, Settings, profit figures or delete buttons.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.admin_panel_settings,
                                        size: 16,
                                      ),
                                      SizedBox(width: 6),
                                      Text('Owner'),
                                    ],
                                  ),
                                ),
                                selected: currentRole == UserRole.owner,
                                selectedColor: AppColors.primaryLight,
                                onSelected: (selected) {
                                  if (selected) {
                                    auth.switchRole(UserRole.owner);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Switched to Owner role'),
                                        backgroundColor: AppColors.primary,
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.badge, size: 16),
                                      SizedBox(width: 6),
                                      Text('Staff'),
                                    ],
                                  ),
                                ),
                                selected: currentRole == UserRole.staff,
                                selectedColor: AppColors.primaryLight,
                                onSelected: (selected) {
                                  if (selected) {
                                    auth.switchRole(UserRole.staff);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Switched to Staff role'),
                                        backgroundColor: AppColors.warning,
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.security, size: 16),
                            label: const Text(
                              'Test Owner-Only Guard (Open Reports)',
                            ),
                            onPressed: () {
                              Navigator.pushNamed(context, '/reports');
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // Demo Data Management Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pharmacy Demo Data',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Load ~17 realistic medicines (Panadol, Calpol, Augmentin, Brufen, Flagyl...), batches covering all states (in stock, low stock, out of stock, expired, near expiry, controlled), suppliers, doctors, sales, and expenses.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(
                              Icons.cloud_download_outlined,
                              size: 18,
                            ),
                            label: const Text('Load Demo Data'),
                            onPressed: () async {
                              final inv = context.read<InventoryViewModel>();
                              final bill = context.read<BillingViewModel>();
                              final sup = context.read<SupplierViewModel>();
                              final rx = context.read<PrescriptionViewModel>();
                              final fin = context.read<FinanceViewModel>();
                              final settings = context.read<SettingsViewModel>();

                              FirestoreService? fs;
                              try {
                                fs = context.read<FirestoreService>();
                              } catch (_) {}

                              final err = await settings.loadDemoDataWithSync(
                                firestoreService: fs,
                                inventory: inv,
                                billing: bill,
                                supplier: sup,
                                prescription: rx,
                                finance: fin,
                              );

                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    err == null
                                        ? 'Demo data loaded & synced to Cloud Firestore collections!'
                                        : 'Loaded locally, but Firestore sync failed: $err',
                                  ),
                                  backgroundColor: err == null
                                      ? AppColors.success
                                      : AppColors.danger,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(
                              Icons.delete_sweep_outlined,
                              size: 18,
                              color: AppColors.danger,
                            ),
                            label: const Text(
                              'Clear Demo Data',
                              style: TextStyle(color: AppColors.danger),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.danger),
                            ),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Clear Demo Data?'),
                                  content: const Text(
                                    'This will reset the app back to empty state. Are you sure?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.danger,
                                      ),
                                      child: const Text('Clear All'),
                                    ),
                                  ],
                                ),
                              );

                              if (confirm == true) {
                                final inv = context.read<InventoryViewModel>();
                                final bill = context.read<BillingViewModel>();
                                final sup = context.read<SupplierViewModel>();
                                final rx =
                                    context.read<PrescriptionViewModel>();
                                final fin = context.read<FinanceViewModel>();
                                final settings =
                                    context.read<SettingsViewModel>();

                                FirestoreService? fs;
                                try {
                                  fs = context.read<FirestoreService>();
                                } catch (_) {}

                                final err = await settings.clearDemoDataWithSync(
                                  firestoreService: fs,
                                  inventory: inv,
                                  billing: bill,
                                  supplier: sup,
                                  prescription: rx,
                                  finance: fin,
                                );

                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      err == null
                                          ? 'All demo data cleared from app & Cloud Firestore.'
                                          : 'Cleared locally, but Firestore clear failed: $err',
                                    ),
                                    backgroundColor: err == null
                                        ? AppColors.textPrimary
                                        : AppColors.danger,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Cloud Firestore Status & Collections Card
            const _FirestoreStatusCard(),
          ],
        ),
      ),
    );
  }
}

class _FirestoreStatusCard extends StatelessWidget {
  const _FirestoreStatusCard();

  FirestoreService? _tryWatchFirestore(BuildContext context) {
    try {
      return Provider.of<FirestoreService>(context);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fs = _tryWatchFirestore(context);
    final inv = context.watch<InventoryViewModel>();
    final bill = context.watch<BillingViewModel>();
    final sup = context.watch<SupplierViewModel>();
    final rx = context.watch<PrescriptionViewModel>();
    final fin = context.watch<FinanceViewModel>();
    final setProv = context.watch<SettingsViewModel>();

    final connected = fs?.isConnected ?? false;
    final error = fs?.lastError;
    final authUid = fs?.authUid;
    final authError = fs?.authError;

    final counts = <String, int>{
      FirestoreCollections.storeSettings: 1,
      FirestoreCollections.categories: inv.categories.length,
      FirestoreCollections.medicines: inv.allMedicines.length,
      FirestoreCollections.batches: inv.allBatches.length,
      FirestoreCollections.stockAdjustments: inv.adjustments.length,
      FirestoreCollections.sales: bill.sales.length,
      FirestoreCollections.heldBills: bill.heldBills.length,
      FirestoreCollections.saleReturns: bill.returns.length,
      FirestoreCollections.suppliers: sup.allSuppliers.length,
      FirestoreCollections.supplierLedger: sup.allLedgerEntries.length,
      FirestoreCollections.purchaseOrders: sup.purchaseOrders.length,
      FirestoreCollections.purchaseReturns: sup.purchaseReturns.length,
      FirestoreCollections.doctors: rx.doctors.length,
      FirestoreCollections.prescriptions: rx.prescriptions.length,
      FirestoreCollections.controlledDrugEntries: rx.controlledEntries.length,
      FirestoreCollections.cashRegisters: fin.currentCashRegister == null ? 0 : 1,
      FirestoreCollections.expenses: fin.expenses.length,
      FirestoreCollections.dailyClosings: fin.dailyClosings.length,
      FirestoreCollections.users: setProv.staffList.length,
      FirestoreCollections.activityLogs: setProv.activityLogs.length,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  connected ? Icons.cloud_done : Icons.cloud_off,
                  color: connected ? AppColors.success : AppColors.warning,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Cloud Firestore Database',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    connected ? 'Connected' : 'Check Rules',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: connected ? AppColors.success : AppColors.danger,
                    ),
                  ),
                  backgroundColor:
                      (connected ? AppColors.success : AppColors.danger)
                          .withValues(alpha: 0.12),
                  side: BorderSide.none,
                ),
              ],
            ),
            if (authUid != null || authError != null) ...[
              const SizedBox(height: 8),
              Text(
                authUid != null
                    ? 'Firebase Auth Session: Active (${authUid.substring(0, authUid.length > 8 ? 8 : authUid.length)}...)'
                    : 'Anonymous Auth disabled or skipped ($authError)',
                style: TextStyle(
                  fontSize: 11,
                  color: authUid != null ? AppColors.success : AppColors.warning,
                ),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Firestore error: $error\nEnsure Cloud Firestore Rules allow read/write (or Anonymous Auth is enabled).',
                  style: const TextStyle(fontSize: 11, color: AppColors.danger),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: counts.entries
                  .map(
                    (e) => Chip(
                      label: Text(
                        '${e.key}: ${e.value}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
            if (fs != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.sync, size: 18),
                  label: Text(
                    fs.isSyncing ? 'Syncing...' : 'Reconnect & Refresh Collections',
                  ),
                  onPressed: fs.isSyncing
                      ? null
                      : () async {
                          await fs.initAll();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  fs.lastError == null
                                      ? 'Firestore collections synced successfully!'
                                      : 'Sync error: ${fs.lastError}',
                                ),
                                backgroundColor: fs.lastError == null
                                    ? AppColors.success
                                    : AppColors.danger,
                              ),
                            );
                          }
                        },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
