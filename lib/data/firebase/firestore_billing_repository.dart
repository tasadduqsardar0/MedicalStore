import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/sale_model.dart';
import '../repositories/billing_repository.dart';
import '../repositories/demo_data.dart';
import 'firestore_collections.dart';
import 'firestore_sync_base.dart';

class FirestoreBillingRepository
    with FirestoreSyncBase
    implements BillingRepository {
  @override
  final FirebaseFirestore firestore;

  final List<Sale> _sales = [];
  final List<HeldBill> _heldBills = [];
  final List<SaleReturn> _returns = [];

  FirestoreBillingRepository({FirebaseFirestore? firestore})
    : firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> init() async {
    final results = await Future.wait([
      loadCollection(
        FirestoreCollections.sales,
        (map, id) => Sale.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.heldBills,
        (map, id) => HeldBill.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.saleReturns,
        (map, id) => SaleReturn.fromMap(map, id: id),
      ),
    ]);

    _applySales(results[0] as List<Sale>);
    _applyHeldBills(results[1] as List<HeldBill>);
    _applyReturns(results[2] as List<SaleReturn>);

    listenCollection(
      FirestoreCollections.sales,
      (map, id) => Sale.fromMap(map, id: id),
      _applySales,
    );
    listenCollection(
      FirestoreCollections.heldBills,
      (map, id) => HeldBill.fromMap(map, id: id),
      _applyHeldBills,
    );
    listenCollection(
      FirestoreCollections.saleReturns,
      (map, id) => SaleReturn.fromMap(map, id: id),
      _applyReturns,
    );
  }

  void _applySales(List<Sale> items) {
    items.sort((a, b) => b.date.compareTo(a.date));
    _sales
      ..clear()
      ..addAll(items);
  }

  void _applyHeldBills(List<HeldBill> items) {
    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _heldBills
      ..clear()
      ..addAll(items);
  }

  void _applyReturns(List<SaleReturn> items) {
    items.sort((a, b) => b.date.compareTo(a.date));
    _returns
      ..clear()
      ..addAll(items);
  }

  @override
  List<Sale> getSales() => List.unmodifiable(_sales);

  @override
  Sale? getSaleById(String id) {
    for (final s in _sales) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Sale? getSaleByInvoiceNumber(String invoiceNumber) {
    final clean = invoiceNumber.trim().toLowerCase();
    for (final s in _sales) {
      if (s.invoiceNumber.toLowerCase() == clean) return s;
    }
    return null;
  }

  @override
  void addSale(Sale sale) {
    _sales.insert(0, sale);
    unawaited(writeDoc(FirestoreCollections.sales, sale.id, sale.toMap()));
  }

  @override
  List<HeldBill> getHeldBills() => List.unmodifiable(_heldBills);

  @override
  void addHeldBill(HeldBill bill) {
    _heldBills.insert(0, bill);
    unawaited(writeDoc(FirestoreCollections.heldBills, bill.id, bill.toMap()));
  }

  @override
  void removeHeldBill(String id) {
    _heldBills.removeWhere((b) => b.id == id);
    unawaited(removeDoc(FirestoreCollections.heldBills, id));
  }

  @override
  List<SaleReturn> getReturns() => List.unmodifiable(_returns);

  @override
  void addReturn(SaleReturn saleReturn) {
    _returns.insert(0, saleReturn);
    unawaited(
      writeDoc(
        FirestoreCollections.saleReturns,
        saleReturn.id,
        saleReturn.toMap(),
      ),
    );
  }

  @override
  int getNextInvoiceSequence() =>
      nextSequenceFromCodes(_sales.map((s) => s.invoiceNumber), 1000);

  @override
  int getNextReturnSequence() =>
      nextSequenceFromCodes(_returns.map((r) => r.returnNumber), 3000);

  @override
  void loadDemoData() {
    unawaited(loadDemoDataAsync());
  }

  Future<void> loadDemoDataAsync() async {
    final demoSales = DemoData.sales;
    final demoHeldBills = DemoData.heldBills;
    final demoReturns = DemoData.saleReturns;

    _applySales(List.of(demoSales));
    _applyHeldBills(List.of(demoHeldBills));
    _applyReturns(List.of(demoReturns));

    await Future.wait([
      replaceCollection<Sale>(
        collection: FirestoreCollections.sales,
        items: demoSales,
        getId: (s) => s.id,
        toMap: (s) => s.toMap(),
      ),
      replaceCollection<HeldBill>(
        collection: FirestoreCollections.heldBills,
        items: demoHeldBills,
        getId: (h) => h.id,
        toMap: (h) => h.toMap(),
      ),
      replaceCollection<SaleReturn>(
        collection: FirestoreCollections.saleReturns,
        items: demoReturns,
        getId: (r) => r.id,
        toMap: (r) => r.toMap(),
      ),
    ]);
  }

  @override
  void clearData() {
    unawaited(clearDataAsync());
  }

  Future<void> clearDataAsync() async {
    _sales.clear();
    _heldBills.clear();
    _returns.clear();

    await Future.wait([
      clearCollection(FirestoreCollections.sales),
      clearCollection(FirestoreCollections.heldBills),
      clearCollection(FirestoreCollections.saleReturns),
    ]);
  }
}
