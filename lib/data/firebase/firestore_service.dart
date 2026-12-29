import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/foundation.dart';

import 'firestore_billing_repository.dart';
import 'firestore_collections.dart';
import 'firestore_finance_repository.dart';
import 'firestore_inventory_repository.dart';
import 'firestore_prescription_repository.dart';
import 'firestore_settings_repository.dart';
import 'firestore_staff_repository.dart';
import 'firestore_supplier_repository.dart';
import 'firestore_sync_base.dart';

/// Coordinates initialization, connection state, awaited batch sync, backup export,
/// and real-time listeners across all 7 Cloud Firestore repositories.
class FirestoreService extends ChangeNotifier {
  final FirestoreInventoryRepository inventory;
  final FirestoreBillingRepository billing;
  final FirestoreSupplierRepository supplier;
  final FirestorePrescriptionRepository prescription;
  final FirestoreFinanceRepository finance;
  final FirestoreStaffRepository staff;
  final FirestoreSettingsRepository settings;

  bool _isInitialized = false;
  bool _isSyncing = false;
  String? _authUid;
  String? _authError;

  FirestoreService({FirebaseFirestore? firestore})
    : inventory = FirestoreInventoryRepository(firestore: firestore),
      billing = FirestoreBillingRepository(firestore: firestore),
      supplier = FirestoreSupplierRepository(firestore: firestore),
      prescription = FirestorePrescriptionRepository(firestore: firestore),
      finance = FirestoreFinanceRepository(firestore: firestore),
      staff = FirestoreStaffRepository(firestore: firestore),
      settings = FirestoreSettingsRepository(firestore: firestore);

  List<FirestoreSyncBase> get _repos => [
    inventory,
    billing,
    supplier,
    prescription,
    finance,
    staff,
    settings,
  ];

  bool get isInitialized => _isInitialized;
  bool get isSyncing => _isSyncing;
  String? get authUid => _authUid;
  String? get authError => _authError;

  bool get isConnected =>
      _repos.every((r) => r.lastError == null) &&
      _repos.any((r) => r.isConnected);

  String? get lastError {
    for (final repo in _repos) {
      if (repo.lastError != null) return repo.lastError;
    }
    return null;
  }

  Future<void> initAll() async {
    _isSyncing = true;
    _authError = null;
    notifyListeners();

    // Sign in anonymously if Anonymous Auth is enabled in Firebase Console.
    // Fails softly if disabled so temporary test-mode rules still work.
    try {
      final fbAuth = fb_auth.FirebaseAuth.instance;
      if (fbAuth.currentUser == null) {
        final cred = await fbAuth.signInAnonymously();
        _authUid = cred.user?.uid;
      } else {
        _authUid = fbAuth.currentUser?.uid;
      }
    } catch (e) {
      _authUid = null;
      _authError = e.toString();
      debugPrint('[FirestoreService] Anonymous auth skipped: $e');
    }

    await Future.wait([
      inventory.init(),
      billing.init(),
      supplier.init(),
      prescription.init(),
      finance.init(),
      staff.init(),
      settings.init(),
    ]);

    _isInitialized = true;
    _isSyncing = false;
    notifyListeners();
  }

  /// Loads demo data locally AND awaits full Cloud Firestore batch commits.
  /// Returns null on success, or an error string if Firestore rejected writes.
  Future<String?> loadAllDemoDataAndSync() async {
    _isSyncing = true;
    notifyListeners();

    await Future.wait([
      inventory.loadDemoDataAsync(),
      billing.loadDemoDataAsync(),
      supplier.loadDemoDataAsync(),
      prescription.loadDemoDataAsync(),
      finance.loadDemoDataAsync(),
      staff.loadDemoDataAsync(),
      settings.ensurePersisted(),
    ]);

    _isSyncing = false;
    notifyListeners();
    return lastError;
  }

  /// Clears demo/operational collections locally AND awaits Cloud Firestore batch deletes.
  Future<String?> clearAllDataAndSync() async {
    _isSyncing = true;
    notifyListeners();

    await Future.wait([
      inventory.clearDataAsync(),
      billing.clearDataAsync(),
      supplier.clearDataAsync(),
      prescription.clearDataAsync(),
      finance.clearDataAsync(),
      staff.clearDataAsync(),
    ]);

    _isSyncing = false;
    notifyListeners();
    return lastError;
  }

  /// Builds a real JSON export containing all Cloud Firestore collections currently cached.
  String exportFullBackupJson() {
    final payload = <String, dynamic>{
      'exportedAt': DateTime.now().toIso8601String(),
      'project': 'tariq-medical-store',
      'collections': {
        FirestoreCollections.storeSettings: settings.getSettings().toMap(),
        FirestoreCollections.categories:
            inventory.getCategories().map((e) => e.toMap()).toList(),
        FirestoreCollections.medicines:
            inventory.getMedicines().map((e) => e.toMap()).toList(),
        FirestoreCollections.batches:
            inventory.getBatches().map((e) => e.toMap()).toList(),
        FirestoreCollections.stockAdjustments:
            inventory.getAdjustments().map((e) => e.toMap()).toList(),
        FirestoreCollections.sales:
            billing.getSales().map((e) => e.toMap()).toList(),
        FirestoreCollections.heldBills:
            billing.getHeldBills().map((e) => e.toMap()).toList(),
        FirestoreCollections.saleReturns:
            billing.getReturns().map((e) => e.toMap()).toList(),
        FirestoreCollections.suppliers:
            supplier.getSuppliers().map((e) => e.toMap()).toList(),
        FirestoreCollections.supplierLedger:
            supplier.getLedgerEntries().map((e) => e.toMap()).toList(),
        FirestoreCollections.purchaseOrders:
            supplier.getPurchaseOrders().map((e) => e.toMap()).toList(),
        FirestoreCollections.purchaseReturns:
            supplier.getPurchaseReturns().map((e) => e.toMap()).toList(),
        FirestoreCollections.doctors:
            prescription.getDoctors().map((e) => e.toMap()).toList(),
        FirestoreCollections.prescriptions:
            prescription.getPrescriptions().map((e) => e.toMap()).toList(),
        FirestoreCollections.controlledDrugEntries:
            prescription.getControlledEntries().map((e) => e.toMap()).toList(),
        FirestoreCollections.expenses:
            finance.getExpenses().map((e) => e.toMap()).toList(),
        FirestoreCollections.cashRegisters: finance.getCurrentCashRegister() == null
            ? <Map<String, dynamic>>[]
            : [finance.getCurrentCashRegister()!.toMap()],
        FirestoreCollections.dailyClosings:
            finance.getDailyClosings().map((e) => e.toMap()).toList(),
        FirestoreCollections.users:
            staff.getStaffList().map((e) => e.toMap()).toList(),
        FirestoreCollections.activityLogs:
            staff.getActivityLogs().map((e) => e.toMap()).toList(),
      },
    };

    return const JsonEncoder.withIndent('  ', _jsonEncodable).convert(payload);
  }

  static Object? _jsonEncodable(Object? value) {
    if (value is Timestamp) return value.toDate().toIso8601String();
    if (value is DateTime) return value.toIso8601String();
    return value.toString();
  }

  Future<void> disposeAll() async {
    await Future.wait(_repos.map((r) => r.disposeListeners()));
  }

  void refresh() => notifyListeners();
}
