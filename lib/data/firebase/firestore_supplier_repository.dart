import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/purchase_order_model.dart';
import '../models/supplier_model.dart';
import '../repositories/demo_data.dart';
import '../repositories/supplier_repository.dart';
import 'firestore_collections.dart';
import 'firestore_sync_base.dart';

class FirestoreSupplierRepository
    with FirestoreSyncBase
    implements SupplierRepository {
  @override
  final FirebaseFirestore firestore;

  final List<Supplier> _suppliers = [];
  final List<SupplierLedgerEntry> _ledger = [];
  final List<PurchaseOrder> _purchaseOrders = [];
  final List<PurchaseReturn> _purchaseReturns = [];

  FirestoreSupplierRepository({FirebaseFirestore? firestore})
    : firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> init() async {
    final results = await Future.wait([
      loadCollection(
        FirestoreCollections.suppliers,
        (map, id) => Supplier.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.supplierLedger,
        (map, id) => SupplierLedgerEntry.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.purchaseOrders,
        (map, id) => PurchaseOrder.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.purchaseReturns,
        (map, id) => PurchaseReturn.fromMap(map, id: id),
      ),
    ]);

    _applySuppliers(results[0] as List<Supplier>);
    _applyLedger(results[1] as List<SupplierLedgerEntry>);
    _applyOrders(results[2] as List<PurchaseOrder>);
    _applyReturns(results[3] as List<PurchaseReturn>);

    listenCollection(
      FirestoreCollections.suppliers,
      (map, id) => Supplier.fromMap(map, id: id),
      _applySuppliers,
    );
    listenCollection(
      FirestoreCollections.supplierLedger,
      (map, id) => SupplierLedgerEntry.fromMap(map, id: id),
      _applyLedger,
    );
    listenCollection(
      FirestoreCollections.purchaseOrders,
      (map, id) => PurchaseOrder.fromMap(map, id: id),
      _applyOrders,
    );
    listenCollection(
      FirestoreCollections.purchaseReturns,
      (map, id) => PurchaseReturn.fromMap(map, id: id),
      _applyReturns,
    );
  }

  void _applySuppliers(List<Supplier> items) {
    items.sort((a, b) => a.companyName.compareTo(b.companyName));
    _suppliers
      ..clear()
      ..addAll(items);
  }

  void _applyLedger(List<SupplierLedgerEntry> items) {
    items.sort((a, b) => b.date.compareTo(a.date));
    _ledger
      ..clear()
      ..addAll(items);
  }

  void _applyOrders(List<PurchaseOrder> items) {
    items.sort((a, b) => b.orderDate.compareTo(a.orderDate));
    _purchaseOrders
      ..clear()
      ..addAll(items);
  }

  void _applyReturns(List<PurchaseReturn> items) {
    items.sort((a, b) => b.date.compareTo(a.date));
    _purchaseReturns
      ..clear()
      ..addAll(items);
  }

  @override
  List<Supplier> getSuppliers() => List.unmodifiable(_suppliers);

  @override
  Supplier? getSupplierById(String id) {
    for (final s in _suppliers) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  void addSupplier(Supplier supplier) {
    _suppliers.add(supplier);
    unawaited(
      writeDoc(FirestoreCollections.suppliers, supplier.id, supplier.toMap()),
    );
  }

  @override
  void updateSupplier(Supplier supplier) {
    final idx = _suppliers.indexWhere((s) => s.id == supplier.id);
    if (idx != -1) _suppliers[idx] = supplier;
    unawaited(
      writeDoc(FirestoreCollections.suppliers, supplier.id, supplier.toMap()),
    );
  }

  @override
  void deleteSupplier(String id) {
    _suppliers.removeWhere((s) => s.id == id);
    unawaited(removeDoc(FirestoreCollections.suppliers, id));
  }

  @override
  List<SupplierLedgerEntry> getLedgerEntries() => List.unmodifiable(_ledger);

  @override
  List<SupplierLedgerEntry> getLedgerForSupplier(String supplierId) {
    return _ledger.where((e) => e.supplierId == supplierId).toList();
  }

  @override
  void addLedgerEntry(SupplierLedgerEntry entry) {
    _ledger.insert(0, entry);
    unawaited(
      writeDoc(FirestoreCollections.supplierLedger, entry.id, entry.toMap()),
    );

    final sIdx = _suppliers.indexWhere((s) => s.id == entry.supplierId);
    if (sIdx != -1) {
      final updated = _suppliers[sIdx].copyWith(
        balancePayable: entry.balanceAfter,
      );
      _suppliers[sIdx] = updated;
      unawaited(
        writeDoc(FirestoreCollections.suppliers, updated.id, updated.toMap()),
      );
    }
  }

  @override
  List<PurchaseOrder> getPurchaseOrders() => List.unmodifiable(_purchaseOrders);

  @override
  PurchaseOrder? getPurchaseOrderById(String id) {
    for (final po in _purchaseOrders) {
      if (po.id == id) return po;
    }
    return null;
  }

  @override
  void addPurchaseOrder(PurchaseOrder order) {
    _purchaseOrders.insert(0, order);
    unawaited(
      writeDoc(FirestoreCollections.purchaseOrders, order.id, order.toMap()),
    );
  }

  @override
  void updatePurchaseOrder(PurchaseOrder order) {
    final idx = _purchaseOrders.indexWhere((po) => po.id == order.id);
    if (idx != -1) _purchaseOrders[idx] = order;
    unawaited(
      writeDoc(FirestoreCollections.purchaseOrders, order.id, order.toMap()),
    );
  }

  @override
  List<PurchaseReturn> getPurchaseReturns() =>
      List.unmodifiable(_purchaseReturns);

  @override
  void addPurchaseReturn(PurchaseReturn pReturn) {
    _purchaseReturns.insert(0, pReturn);
    unawaited(
      writeDoc(
        FirestoreCollections.purchaseReturns,
        pReturn.id,
        pReturn.toMap(),
      ),
    );
  }

  @override
  int getNextPOSequence() =>
      nextSequenceFromCodes(_purchaseOrders.map((po) => po.poNumber), 2000);

  @override
  int getNextPRSequence() =>
      nextSequenceFromCodes(_purchaseReturns.map((pr) => pr.returnNumber), 2000);

  @override
  void loadDemoData() {
    unawaited(loadDemoDataAsync());
  }

  Future<void> loadDemoDataAsync() async {
    final demoSuppliers = DemoData.suppliers;
    final demoLedger = DemoData.supplierLedgerEntries;
    final demoOrders = DemoData.purchaseOrders;
    final demoPurchaseReturns = DemoData.purchaseReturns;

    _applySuppliers(List.of(demoSuppliers));
    _applyLedger(List.of(demoLedger));
    _applyOrders(List.of(demoOrders));
    _applyReturns(List.of(demoPurchaseReturns));

    await Future.wait([
      replaceCollection<Supplier>(
        collection: FirestoreCollections.suppliers,
        items: demoSuppliers,
        getId: (s) => s.id,
        toMap: (s) => s.toMap(),
      ),
      replaceCollection<SupplierLedgerEntry>(
        collection: FirestoreCollections.supplierLedger,
        items: demoLedger,
        getId: (l) => l.id,
        toMap: (l) => l.toMap(),
      ),
      replaceCollection<PurchaseOrder>(
        collection: FirestoreCollections.purchaseOrders,
        items: demoOrders,
        getId: (po) => po.id,
        toMap: (po) => po.toMap(),
      ),
      replaceCollection<PurchaseReturn>(
        collection: FirestoreCollections.purchaseReturns,
        items: demoPurchaseReturns,
        getId: (pr) => pr.id,
        toMap: (pr) => pr.toMap(),
      ),
    ]);
  }

  @override
  void clearData() {
    unawaited(clearDataAsync());
  }

  Future<void> clearDataAsync() async {
    _suppliers.clear();
    _ledger.clear();
    _purchaseOrders.clear();
    _purchaseReturns.clear();

    await Future.wait([
      clearCollection(FirestoreCollections.suppliers),
      clearCollection(FirestoreCollections.supplierLedger),
      clearCollection(FirestoreCollections.purchaseOrders),
      clearCollection(FirestoreCollections.purchaseReturns),
    ]);
  }
}
