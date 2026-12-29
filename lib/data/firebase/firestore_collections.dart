import 'package:cloud_firestore/cloud_firestore.dart';

/// Canonical Cloud Firestore collection and document names for Tariq Medical Store.
class FirestoreCollections {
  FirestoreCollections._();

  // Inventory
  static const String categories = 'categories';
  static const String medicines = 'medicines';
  static const String batches = 'batches';
  static const String stockAdjustments = 'stock_adjustments';

  // Billing & Sales
  static const String sales = 'sales';
  static const String heldBills = 'held_bills';
  static const String saleReturns = 'sale_returns';

  // Purchasing & Suppliers
  static const String suppliers = 'suppliers';
  static const String supplierLedger = 'supplier_ledger';
  static const String purchaseOrders = 'purchase_orders';
  static const String purchaseReturns = 'purchase_returns';

  // Prescriptions & Controlled Drugs
  static const String doctors = 'doctors';
  static const String prescriptions = 'prescriptions';
  static const String controlledDrugEntries = 'controlled_drug_entries';

  // Finance
  static const String cashRegisters = 'cash_registers';
  static const String expenses = 'expenses';
  static const String dailyClosings = 'daily_closings';

  // Staff, Logs & Settings
  static const String users = 'users';
  static const String activityLogs = 'activity_logs';
  static const String storeSettings = 'store_settings';
  static const String storeSettingsDocId = 'config';

  static const List<String> allCollections = [
    categories,
    medicines,
    batches,
    stockAdjustments,
    sales,
    heldBills,
    saleReturns,
    suppliers,
    supplierLedger,
    purchaseOrders,
    purchaseReturns,
    doctors,
    prescriptions,
    controlledDrugEntries,
    cashRegisters,
    expenses,
    dailyClosings,
    users,
    activityLogs,
    storeSettings,
  ];
}

/// Shared parsing helpers for converting between Firestore documents and Dart models.
class FirestoreParsers {
  FirestoreParsers._();

  static Timestamp toTimestamp(DateTime date) => Timestamp.fromDate(date);

  static Timestamp? toNullableTimestamp(DateTime? date) =>
      date == null ? null : Timestamp.fromDate(date);

  static DateTime parseDate(dynamic value, {DateTime? fallback}) {
    final parsed = parseNullableDate(value);
    return parsed ?? fallback ?? DateTime.now();
  }

  static DateTime? parseNullableDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
    return null;
  }

  static double parseDouble(dynamic value, {double fallback = 0.0}) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? fallback;
  }

  static int parseInt(dynamic value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? fallback;
  }

  static bool parseBool(dynamic value, {bool fallback = false}) {
    if (value is bool) return value;
    return fallback;
  }

  static T parseEnum<T extends Enum>(
    List<T> values,
    dynamic raw,
    T fallback,
  ) {
    if (raw == null) return fallback;
    final target = raw.toString();
    for (final v in values) {
      if (v.name == target) return v;
    }
    return fallback;
  }
}
