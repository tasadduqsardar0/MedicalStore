import '../data/firebase/firestore_service.dart';
import '../data/models/audit_model.dart';
import '../data/models/settings_model.dart';
import '../data/models/user_model.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/staff_repository.dart';
import 'base_view_model.dart';
import 'billing_view_model.dart';
import 'finance_view_model.dart';
import 'inventory_view_model.dart';
import 'prescription_view_model.dart';
import 'supplier_view_model.dart';

/// ViewModel managing store configuration, staff accounts, activity logs,
/// and global demo data / Cloud Firestore synchronization.
class SettingsViewModel extends BaseViewModel {
  final SettingsRepository _settingsRepository;
  final StaffRepository _staffRepository;

  SettingsViewModel({
    required SettingsRepository settingsRepository,
    required StaffRepository staffRepository,
  }) : _settingsRepository = settingsRepository,
       _staffRepository = staffRepository;

  StoreSettings get settings => _settingsRepository.getSettings();

  void updateSettings(StoreSettings newSettings) {
    _settingsRepository.updateSettings(newSettings);
    setSuccess();
  }

  // --- Staff Management ---
  List<User> get staffList => _staffRepository.getStaffList();

  /// Validates unique username in the ViewModel and creates or updates a staff user.
  bool saveStaff({
    String? existingStaffId,
    required String name,
    required String username,
    required String password,
    required UserRole role,
    required String phone,
    required bool isActive,
  }) {
    final cleanUsername = username.trim().toLowerCase();
    final duplicateExists = staffList.any(
      (u) =>
          u.username.toLowerCase() == cleanUsername && u.id != existingStaffId,
    );
    if (duplicateExists) {
      setError('Username already exists. Please choose another.');
      return false;
    }

    final isEditing = existingStaffId != null;
    final user = User(
      id: isEditing
          ? existingStaffId
          : 'staff-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      username: cleanUsername,
      password: password.trim(),
      role: role,
      phone: phone.trim(),
      isActive: isActive,
    );

    if (isEditing) {
      updateStaff(user);
    } else {
      addStaff(user);
    }
    setSuccess();
    return true;
  }

  void addStaff(User user) {
    _staffRepository.addUser(user);
    notifyListenersSafely();
  }

  void updateStaff(User user) {
    _staffRepository.updateUser(user);
    notifyListenersSafely();
  }

  void deleteStaff(String id) {
    _staffRepository.deleteUser(id);
    notifyListenersSafely();
  }

  // --- Activity Logs ---
  List<ActivityLog> get activityLogs => _staffRepository.getActivityLogs();

  void logActivity({
    required String userName,
    required String role,
    required String action,
    required String details,
  }) {
    final log = ActivityLog(
      id: 'act-${DateTime.now().millisecondsSinceEpoch}',
      timestamp: DateTime.now(),
      userName: userName,
      role: role,
      action: action,
      details: details,
    );
    _staffRepository.logActivity(log);
    notifyListenersSafely();
  }

  // --- Global Demo Data Operations ---
  void loadAllDemoData({
    required InventoryViewModel inventory,
    required BillingViewModel billing,
    required SupplierViewModel supplier,
    required PrescriptionViewModel prescription,
    required FinanceViewModel finance,
  }) {
    inventory.loadDemoData();
    billing.loadDemoData();
    supplier.loadDemoData();
    prescription.loadDemoData();
    finance.loadDemoData();
    _staffRepository.loadDemoData();
    notifyListenersSafely();
  }

  void clearAllDemoData({
    required InventoryViewModel inventory,
    required BillingViewModel billing,
    required SupplierViewModel supplier,
    required PrescriptionViewModel prescription,
    required FinanceViewModel finance,
  }) {
    inventory.clearData();
    billing.clearData();
    supplier.clearData();
    prescription.clearData();
    finance.clearData();
    _staffRepository.clearData();
    notifyListenersSafely();
  }

  Future<String?> loadDemoDataWithSync({
    FirestoreService? firestoreService,
    required InventoryViewModel inventory,
    required BillingViewModel billing,
    required SupplierViewModel supplier,
    required PrescriptionViewModel prescription,
    required FinanceViewModel finance,
  }) async {
    setBusy();
    String? err;
    if (firestoreService != null) {
      err = await firestoreService.loadAllDemoDataAndSync();
      inventory.refresh();
      billing.refresh();
      supplier.refresh();
      prescription.refresh();
      finance.refresh();
      refresh();
    } else {
      loadAllDemoData(
        inventory: inventory,
        billing: billing,
        supplier: supplier,
        prescription: prescription,
        finance: finance,
      );
    }
    if (err != null) {
      setError(err);
    } else {
      setSuccess();
    }
    return err;
  }

  Future<String?> clearDemoDataWithSync({
    FirestoreService? firestoreService,
    required InventoryViewModel inventory,
    required BillingViewModel billing,
    required SupplierViewModel supplier,
    required PrescriptionViewModel prescription,
    required FinanceViewModel finance,
  }) async {
    setBusy();
    String? err;
    if (firestoreService != null) {
      err = await firestoreService.clearAllDataAndSync();
      inventory.refresh();
      billing.refresh();
      supplier.refresh();
      prescription.refresh();
      finance.refresh();
      refresh();
    } else {
      clearAllDemoData(
        inventory: inventory,
        billing: billing,
        supplier: supplier,
        prescription: prescription,
        finance: finance,
      );
    }
    if (err != null) {
      setError(err);
    } else {
      setSuccess();
    }
    return err;
  }
}
