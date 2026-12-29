import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/finance_model.dart';
import '../repositories/demo_data.dart';
import '../repositories/finance_repository.dart';
import 'firestore_collections.dart';
import 'firestore_sync_base.dart';

class FirestoreFinanceRepository
    with FirestoreSyncBase
    implements FinanceRepository {
  @override
  final FirebaseFirestore firestore;

  CashRegister? _currentRegister;
  final List<Expense> _expenses = [];
  final List<DailyClosingSummary> _closings = [];

  FirestoreFinanceRepository({FirebaseFirestore? firestore})
    : firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> init() async {
    final results = await Future.wait([
      loadCollection(
        FirestoreCollections.cashRegisters,
        (map, id) => CashRegister.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.expenses,
        (map, id) => Expense.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.dailyClosings,
        (map, id) => DailyClosingSummary.fromMap(map, id: id),
      ),
    ]);

    _applyRegisters(results[0] as List<CashRegister>);
    _applyExpenses(results[1] as List<Expense>);
    _applyClosings(results[2] as List<DailyClosingSummary>);

    listenCollection(
      FirestoreCollections.cashRegisters,
      (map, id) => CashRegister.fromMap(map, id: id),
      _applyRegisters,
    );
    listenCollection(
      FirestoreCollections.expenses,
      (map, id) => Expense.fromMap(map, id: id),
      _applyExpenses,
    );
    listenCollection(
      FirestoreCollections.dailyClosings,
      (map, id) => DailyClosingSummary.fromMap(map, id: id),
      _applyClosings,
    );
  }

  void _applyRegisters(List<CashRegister> items) {
    if (items.isEmpty) {
      _currentRegister = null;
      return;
    }
    items.sort((a, b) => b.openingTime.compareTo(a.openingTime));
    final openReg = items.where((r) => r.isOpen).toList();
    _currentRegister = openReg.isNotEmpty ? openReg.first : items.first;
  }

  void _applyExpenses(List<Expense> items) {
    items.sort((a, b) => b.date.compareTo(a.date));
    _expenses
      ..clear()
      ..addAll(items);
  }

  void _applyClosings(List<DailyClosingSummary> items) {
    items.sort((a, b) => b.date.compareTo(a.date));
    _closings
      ..clear()
      ..addAll(items);
  }

  @override
  CashRegister? getCurrentCashRegister() => _currentRegister;

  @override
  void openCashRegister(CashRegister register) {
    _currentRegister = register;
    unawaited(
      writeDoc(
        FirestoreCollections.cashRegisters,
        register.id,
        register.toMap(),
      ),
    );
  }

  @override
  void closeCashRegister(CashRegister register) {
    _currentRegister = register;
    unawaited(
      writeDoc(
        FirestoreCollections.cashRegisters,
        register.id,
        register.toMap(),
      ),
    );
  }

  @override
  List<Expense> getExpenses() => List.unmodifiable(_expenses);

  @override
  void addExpense(Expense expense) {
    _expenses.insert(0, expense);
    unawaited(
      writeDoc(FirestoreCollections.expenses, expense.id, expense.toMap()),
    );
  }

  @override
  List<DailyClosingSummary> getDailyClosings() => List.unmodifiable(_closings);

  @override
  void addDailyClosing(DailyClosingSummary summary) {
    _closings.insert(0, summary);
    unawaited(
      writeDoc(FirestoreCollections.dailyClosings, summary.id, summary.toMap()),
    );
  }

  @override
  void loadDemoData() {
    unawaited(loadDemoDataAsync());
  }

  Future<void> loadDemoDataAsync() async {
    final demoExpenses = DemoData.expenses;
    final demoClosings = DemoData.dailyClosings;
    final demoRegister = CashRegister(
      id: 'reg-1',
      openingTime: DateTime.now().subtract(const Duration(hours: 6)),
      openingCash: 5000.0,
      totalCashSales: 470.0,
      totalCashExpenses: 1150.0,
      expectedCash: 4320.0,
      actualCash: 0.0,
      difference: 0.0,
      isOpen: true,
      openedBy: 'Tariq Mahmood',
    );

    _applyExpenses(List.of(demoExpenses));
    _applyClosings(List.of(demoClosings));
    _currentRegister = demoRegister;

    await Future.wait([
      replaceCollection<Expense>(
        collection: FirestoreCollections.expenses,
        items: demoExpenses,
        getId: (e) => e.id,
        toMap: (e) => e.toMap(),
      ),
      replaceCollection<CashRegister>(
        collection: FirestoreCollections.cashRegisters,
        items: [demoRegister],
        getId: (r) => r.id,
        toMap: (r) => r.toMap(),
      ),
      replaceCollection<DailyClosingSummary>(
        collection: FirestoreCollections.dailyClosings,
        items: demoClosings,
        getId: (d) => d.id,
        toMap: (d) => d.toMap(),
      ),
    ]);
  }

  @override
  void clearData() {
    unawaited(clearDataAsync());
  }

  Future<void> clearDataAsync() async {
    _currentRegister = null;
    _expenses.clear();
    _closings.clear();

    await Future.wait([
      clearCollection(FirestoreCollections.cashRegisters),
      clearCollection(FirestoreCollections.expenses),
      clearCollection(FirestoreCollections.dailyClosings),
    ]);
  }
}
