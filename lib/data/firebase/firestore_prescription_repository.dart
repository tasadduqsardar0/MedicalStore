import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/prescription_model.dart';
import '../repositories/demo_data.dart';
import '../repositories/prescription_repository.dart';
import 'firestore_collections.dart';
import 'firestore_sync_base.dart';

class FirestorePrescriptionRepository
    with FirestoreSyncBase
    implements PrescriptionRepository {
  @override
  final FirebaseFirestore firestore;

  final List<Doctor> _doctors = [];
  final List<Prescription> _prescriptions = [];
  final List<ControlledDrugEntry> _controlled = [];

  FirestorePrescriptionRepository({FirebaseFirestore? firestore})
    : firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> init() async {
    final results = await Future.wait([
      loadCollection(
        FirestoreCollections.doctors,
        (map, id) => Doctor.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.prescriptions,
        (map, id) => Prescription.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.controlledDrugEntries,
        (map, id) => ControlledDrugEntry.fromMap(map, id: id),
      ),
    ]);

    _applyDoctors(results[0] as List<Doctor>);
    _applyPrescriptions(results[1] as List<Prescription>);
    _applyControlled(results[2] as List<ControlledDrugEntry>);

    listenCollection(
      FirestoreCollections.doctors,
      (map, id) => Doctor.fromMap(map, id: id),
      _applyDoctors,
    );
    listenCollection(
      FirestoreCollections.prescriptions,
      (map, id) => Prescription.fromMap(map, id: id),
      _applyPrescriptions,
    );
    listenCollection(
      FirestoreCollections.controlledDrugEntries,
      (map, id) => ControlledDrugEntry.fromMap(map, id: id),
      _applyControlled,
    );
  }

  void _applyDoctors(List<Doctor> items) {
    items.sort((a, b) => a.name.compareTo(b.name));
    _doctors
      ..clear()
      ..addAll(items);
  }

  void _applyPrescriptions(List<Prescription> items) {
    items.sort((a, b) => b.date.compareTo(a.date));
    _prescriptions
      ..clear()
      ..addAll(items);
  }

  void _applyControlled(List<ControlledDrugEntry> items) {
    items.sort((a, b) => b.date.compareTo(a.date));
    _controlled
      ..clear()
      ..addAll(items);
  }

  @override
  List<Doctor> getDoctors() => List.unmodifiable(_doctors);

  @override
  Doctor? getDoctorById(String id) {
    for (final d in _doctors) {
      if (d.id == id) return d;
    }
    return null;
  }

  @override
  void addDoctor(Doctor doctor) {
    _doctors.add(doctor);
    unawaited(writeDoc(FirestoreCollections.doctors, doctor.id, doctor.toMap()));
  }

  @override
  void updateDoctor(Doctor doctor) {
    final idx = _doctors.indexWhere((d) => d.id == doctor.id);
    if (idx != -1) _doctors[idx] = doctor;
    unawaited(writeDoc(FirestoreCollections.doctors, doctor.id, doctor.toMap()));
  }

  @override
  void deleteDoctor(String id) {
    _doctors.removeWhere((d) => d.id == id);
    unawaited(removeDoc(FirestoreCollections.doctors, id));
  }

  @override
  List<Prescription> getPrescriptions() => List.unmodifiable(_prescriptions);

  @override
  Prescription? getPrescriptionById(String id) {
    for (final p in _prescriptions) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  void addPrescription(Prescription prescription) {
    _prescriptions.insert(0, prescription);
    unawaited(
      writeDoc(
        FirestoreCollections.prescriptions,
        prescription.id,
        prescription.toMap(),
      ),
    );
  }

  @override
  void updatePrescription(Prescription prescription) {
    final idx = _prescriptions.indexWhere((p) => p.id == prescription.id);
    if (idx != -1) _prescriptions[idx] = prescription;
    unawaited(
      writeDoc(
        FirestoreCollections.prescriptions,
        prescription.id,
        prescription.toMap(),
      ),
    );
  }

  @override
  List<ControlledDrugEntry> getControlledEntries() =>
      List.unmodifiable(_controlled);

  @override
  void addControlledEntry(ControlledDrugEntry entry) {
    _controlled.insert(0, entry);
    unawaited(
      writeDoc(
        FirestoreCollections.controlledDrugEntries,
        entry.id,
        entry.toMap(),
      ),
    );
  }

  @override
  int getNextRxSequence() =>
      nextSequenceFromCodes(_prescriptions.map((p) => p.rxNumber), 5000);

  @override
  void loadDemoData() {
    unawaited(loadDemoDataAsync());
  }

  Future<void> loadDemoDataAsync() async {
    final demoDoctors = DemoData.doctors;
    final demoPrescriptions = DemoData.prescriptions;
    final demoControlled = DemoData.controlledEntries;

    _applyDoctors(List.of(demoDoctors));
    _applyPrescriptions(List.of(demoPrescriptions));
    _applyControlled(List.of(demoControlled));

    await Future.wait([
      replaceCollection<Doctor>(
        collection: FirestoreCollections.doctors,
        items: demoDoctors,
        getId: (d) => d.id,
        toMap: (d) => d.toMap(),
      ),
      replaceCollection<Prescription>(
        collection: FirestoreCollections.prescriptions,
        items: demoPrescriptions,
        getId: (p) => p.id,
        toMap: (p) => p.toMap(),
      ),
      replaceCollection<ControlledDrugEntry>(
        collection: FirestoreCollections.controlledDrugEntries,
        items: demoControlled,
        getId: (c) => c.id,
        toMap: (c) => c.toMap(),
      ),
    ]);
  }

  @override
  void clearData() {
    unawaited(clearDataAsync());
  }

  Future<void> clearDataAsync() async {
    _doctors.clear();
    _prescriptions.clear();
    _controlled.clear();

    await Future.wait([
      clearCollection(FirestoreCollections.doctors),
      clearCollection(FirestoreCollections.prescriptions),
      clearCollection(FirestoreCollections.controlledDrugEntries),
    ]);
  }
}
