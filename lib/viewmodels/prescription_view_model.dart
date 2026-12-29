import '../data/models/prescription_model.dart';
import '../data/repositories/prescription_repository.dart';
import 'base_view_model.dart';

/// ViewModel managing doctors, prescriptions (Rx), dispensing status,
/// and the controlled drugs compliance register.
class PrescriptionViewModel extends BaseViewModel {
  final PrescriptionRepository _prescriptionRepository;

  PrescriptionViewModel({
    required PrescriptionRepository prescriptionRepository,
  }) : _prescriptionRepository = prescriptionRepository;

  // --- Doctors ---
  List<Doctor> get doctors => _prescriptionRepository.getDoctors();

  Doctor? getDoctorById(String id) => _prescriptionRepository.getDoctorById(id);

  void addDoctor(Doctor doctor) {
    _prescriptionRepository.addDoctor(doctor);
    notifyListenersSafely();
  }

  void updateDoctor(Doctor doctor) {
    _prescriptionRepository.updateDoctor(doctor);
    notifyListenersSafely();
  }

  void deleteDoctor(String id) {
    _prescriptionRepository.deleteDoctor(id);
    notifyListenersSafely();
  }

  // --- Prescriptions ---
  List<Prescription> get prescriptions =>
      _prescriptionRepository.getPrescriptions();

  Prescription? getPrescriptionById(String id) =>
      _prescriptionRepository.getPrescriptionById(id);

  void addPrescription(Prescription rx) {
    _prescriptionRepository.addPrescription(rx);
    notifyListenersSafely();
  }

  void markAsDispensed(String rxId) {
    final rx = getPrescriptionById(rxId);
    if (rx != null) {
      _prescriptionRepository.updatePrescription(
        rx.copyWith(isDispensed: true),
      );
      notifyListenersSafely();
    }
  }

  int get nextRxSuffix => _prescriptionRepository.getNextRxSequence();

  // --- Controlled Drug Register ---
  List<ControlledDrugEntry> get controlledEntries =>
      _prescriptionRepository.getControlledEntries();

  void addControlledEntry(ControlledDrugEntry entry) {
    _prescriptionRepository.addControlledEntry(entry);
    notifyListenersSafely();
  }

  void loadDemoData() {
    _prescriptionRepository.loadDemoData();
    notifyListenersSafely();
  }

  void clearData() {
    _prescriptionRepository.clearData();
    notifyListenersSafely();
  }
}
