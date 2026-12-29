import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/audit_model.dart';
import '../models/batch_model.dart';
import '../models/category_model.dart';
import '../models/medicine_model.dart';
import '../repositories/demo_data.dart';
import '../repositories/inventory_repository.dart';
import 'firestore_collections.dart';
import 'firestore_sync_base.dart';

class FirestoreInventoryRepository
    with FirestoreSyncBase
    implements InventoryRepository {
  @override
  final FirebaseFirestore firestore;

  final List<MedicineCategory> _categories = [];
  final List<Medicine> _medicines = [];
  final List<Batch> _batches = [];
  final List<StockAdjustment> _adjustments = [];

  FirestoreInventoryRepository({FirebaseFirestore? firestore})
    : firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> init() async {
    final results = await Future.wait([
      loadCollection(
        FirestoreCollections.categories,
        (map, id) => MedicineCategory.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.medicines,
        (map, id) => Medicine.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.batches,
        (map, id) => Batch.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.stockAdjustments,
        (map, id) => StockAdjustment.fromMap(map, id: id),
      ),
    ]);

    _applyCategories(results[0] as List<MedicineCategory>);
    _applyMedicines(results[1] as List<Medicine>);
    _applyBatches(results[2] as List<Batch>);
    _applyAdjustments(results[3] as List<StockAdjustment>);

    listenCollection(
      FirestoreCollections.categories,
      (map, id) => MedicineCategory.fromMap(map, id: id),
      _applyCategories,
    );
    listenCollection(
      FirestoreCollections.medicines,
      (map, id) => Medicine.fromMap(map, id: id),
      _applyMedicines,
    );
    listenCollection(
      FirestoreCollections.batches,
      (map, id) => Batch.fromMap(map, id: id),
      _applyBatches,
    );
    listenCollection(
      FirestoreCollections.stockAdjustments,
      (map, id) => StockAdjustment.fromMap(map, id: id),
      _applyAdjustments,
    );
  }

  void _applyCategories(List<MedicineCategory> items) {
    items.sort((a, b) => a.name.compareTo(b.name));
    _categories
      ..clear()
      ..addAll(items);
  }

  void _applyMedicines(List<Medicine> items) {
    items.sort((a, b) => a.name.compareTo(b.name));
    _medicines
      ..clear()
      ..addAll(items);
  }

  void _applyBatches(List<Batch> items) {
    items.sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    _batches
      ..clear()
      ..addAll(items);
  }

  void _applyAdjustments(List<StockAdjustment> items) {
    items.sort((a, b) => b.date.compareTo(a.date));
    _adjustments
      ..clear()
      ..addAll(items);
  }

  @override
  List<MedicineCategory> getCategories() => List.unmodifiable(_categories);

  @override
  MedicineCategory? getCategoryById(String id) {
    for (final c in _categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  @override
  void addCategory(MedicineCategory category) {
    _categories.add(category);
    unawaited(
      writeDoc(FirestoreCollections.categories, category.id, category.toMap()),
    );
  }

  @override
  void updateCategory(MedicineCategory category) {
    final idx = _categories.indexWhere((c) => c.id == category.id);
    if (idx != -1) _categories[idx] = category;
    unawaited(
      writeDoc(FirestoreCollections.categories, category.id, category.toMap()),
    );
  }

  @override
  bool deleteCategory(String id) {
    final hasMeds = _medicines.any((m) => m.categoryId == id);
    if (hasMeds) return false;
    _categories.removeWhere((c) => c.id == id);
    unawaited(removeDoc(FirestoreCollections.categories, id));
    return true;
  }

  @override
  List<Medicine> getMedicines() => List.unmodifiable(_medicines);

  @override
  Medicine? getMedicineById(String id) {
    for (final m in _medicines) {
      if (m.id == id) return m;
    }
    return null;
  }

  @override
  Medicine? getMedicineByBarcode(String barcode) {
    final clean = barcode.trim();
    for (final m in _medicines) {
      if (m.barcode == clean) return m;
    }
    return null;
  }

  @override
  void addMedicine(Medicine medicine) {
    _medicines.add(medicine);
    unawaited(
      writeDoc(FirestoreCollections.medicines, medicine.id, medicine.toMap()),
    );
  }

  @override
  void updateMedicine(Medicine medicine) {
    final idx = _medicines.indexWhere((m) => m.id == medicine.id);
    if (idx != -1) _medicines[idx] = medicine;
    unawaited(
      writeDoc(FirestoreCollections.medicines, medicine.id, medicine.toMap()),
    );
  }

  @override
  bool deleteMedicine(String id) {
    final batches = getBatchesForMedicine(id);
    final totalUnits = batches.fold<int>(0, (total, b) => total + b.quantityUnits);
    if (totalUnits > 0) return false;
    _medicines.removeWhere((m) => m.id == id);
    final orphanBatches = _batches.where((b) => b.medicineId == id).toList();
    _batches.removeWhere((b) => b.medicineId == id);
    unawaited(removeDoc(FirestoreCollections.medicines, id));
    for (final b in orphanBatches) {
      unawaited(removeDoc(FirestoreCollections.batches, b.id));
    }
    return true;
  }

  @override
  List<Batch> getBatches() => List.unmodifiable(_batches);

  @override
  List<Batch> getBatchesForMedicine(String medicineId) {
    return _batches.where((b) => b.medicineId == medicineId).toList();
  }

  @override
  void addBatch(Batch batch) {
    _batches.add(batch);
    unawaited(writeDoc(FirestoreCollections.batches, batch.id, batch.toMap()));
  }

  @override
  void updateBatch(Batch batch) {
    final idx = _batches.indexWhere((b) => b.id == batch.id);
    if (idx != -1) _batches[idx] = batch;
    unawaited(writeDoc(FirestoreCollections.batches, batch.id, batch.toMap()));
  }

  @override
  void deleteBatch(String id) {
    _batches.removeWhere((b) => b.id == id);
    unawaited(removeDoc(FirestoreCollections.batches, id));
  }

  @override
  List<StockAdjustment> getAdjustments() => List.unmodifiable(_adjustments);

  @override
  void addAdjustment(StockAdjustment adjustment) {
    _adjustments.insert(0, adjustment);
    unawaited(
      writeDoc(
        FirestoreCollections.stockAdjustments,
        adjustment.id,
        adjustment.toMap(),
      ),
    );
    final batchIdx = _batches.indexWhere(
      (b) =>
          b.medicineId == adjustment.medicineId &&
          b.batchNumber == adjustment.batchNumber,
    );
    if (batchIdx != -1) {
      final current = _batches[batchIdx];
      final newQty = (current.quantityUnits + adjustment.quantityUnits).clamp(
        0,
        999999,
      );
      final updated = current.copyWith(quantityUnits: newQty);
      _batches[batchIdx] = updated;
      unawaited(
        writeDoc(FirestoreCollections.batches, updated.id, updated.toMap()),
      );
    }
  }

  @override
  void loadDemoData() {
    unawaited(loadDemoDataAsync());
  }

  Future<void> loadDemoDataAsync() async {
    final demoCategories = DemoData.categories;
    final demoMedicines = DemoData.medicines;
    final demoBatches = DemoData.batches;
    final demoAdjustments = DemoData.stockAdjustments;

    _applyCategories(List.of(demoCategories));
    _applyMedicines(List.of(demoMedicines));
    _applyBatches(List.of(demoBatches));
    _applyAdjustments(List.of(demoAdjustments));

    await _syncDemoToFirestore(
      demoCategories,
      demoMedicines,
      demoBatches,
      demoAdjustments,
    );
  }

  Future<void> _syncDemoToFirestore(
    List<MedicineCategory> demoCategories,
    List<Medicine> demoMedicines,
    List<Batch> demoBatches,
    List<StockAdjustment> demoAdjustments,
  ) async {
    await Future.wait([
      replaceCollection<MedicineCategory>(
        collection: FirestoreCollections.categories,
        items: demoCategories,
        getId: (c) => c.id,
        toMap: (c) => c.toMap(),
      ),
      replaceCollection<Medicine>(
        collection: FirestoreCollections.medicines,
        items: demoMedicines,
        getId: (m) => m.id,
        toMap: (m) => m.toMap(),
      ),
      replaceCollection<Batch>(
        collection: FirestoreCollections.batches,
        items: demoBatches,
        getId: (b) => b.id,
        toMap: (b) => b.toMap(),
      ),
      replaceCollection<StockAdjustment>(
        collection: FirestoreCollections.stockAdjustments,
        items: demoAdjustments,
        getId: (a) => a.id,
        toMap: (a) => a.toMap(),
      ),
    ]);
  }

  @override
  void clearData() {
    unawaited(clearDataAsync());
  }

  Future<void> clearDataAsync() async {
    _categories.clear();
    _medicines.clear();
    _batches.clear();
    _adjustments.clear();

    await Future.wait([
      clearCollection(FirestoreCollections.categories),
      clearCollection(FirestoreCollections.medicines),
      clearCollection(FirestoreCollections.batches),
      clearCollection(FirestoreCollections.stockAdjustments),
    ]);
  }
}
