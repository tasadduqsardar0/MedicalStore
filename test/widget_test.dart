import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:tariq_medical_store/core/formatters.dart';
import 'package:tariq_medical_store/core/stock_rules.dart';
import 'package:tariq_medical_store/data/firebase/firestore_collections.dart';
import 'package:tariq_medical_store/data/models/batch_model.dart';
import 'package:tariq_medical_store/data/models/finance_model.dart';
import 'package:tariq_medical_store/data/models/medicine_model.dart';
import 'package:tariq_medical_store/data/models/sale_model.dart';
import 'package:tariq_medical_store/data/models/settings_model.dart';
import 'package:tariq_medical_store/data/models/user_model.dart';
import 'package:tariq_medical_store/data/repositories/billing_repository.dart';
import 'package:tariq_medical_store/data/repositories/demo_data.dart';
import 'package:tariq_medical_store/data/repositories/finance_repository.dart';
import 'package:tariq_medical_store/data/repositories/inventory_repository.dart';
import 'package:tariq_medical_store/data/repositories/prescription_repository.dart';
import 'package:tariq_medical_store/data/repositories/settings_repository.dart';
import 'package:tariq_medical_store/data/repositories/staff_repository.dart';
import 'package:tariq_medical_store/data/repositories/supplier_repository.dart';
import 'package:tariq_medical_store/main.dart';
import 'package:tariq_medical_store/viewmodels/auth_view_model.dart';
import 'package:tariq_medical_store/viewmodels/billing_view_model.dart';
import 'package:tariq_medical_store/viewmodels/finance_view_model.dart';
import 'package:tariq_medical_store/viewmodels/inventory_view_model.dart';
import 'package:tariq_medical_store/viewmodels/prescription_view_model.dart';
import 'package:tariq_medical_store/viewmodels/reports_view_model.dart';
import 'package:tariq_medical_store/viewmodels/settings_view_model.dart';
import 'package:tariq_medical_store/viewmodels/supplier_view_model.dart';

void main() {
  test('Currency formatter formats Pakistani Rupee cleanly', () {
    expect(AppFormatters.currency(1250), 'Rs 1,250');
    expect(AppFormatters.currency(0), 'Rs 0');
  });

  test('StockRules formats packs + loose and enforces FEFO & expiry', () {
    expect(
      StockRules.formatStockDisplay(
        totalUnits: 34,
        unitsPerPack: 10,
        packTypeName: 'Strip',
        unitName: 'Tablet',
      ),
      '3 Strips + 4 Tablets',
    );

    final now = DateTime.now();
    final expiredBatch = Batch(
      id: 'b1',
      medicineId: 'm1',
      batchNumber: 'EXP1',
      expiryDate: now.subtract(const Duration(days: 5)),
      quantityUnits: 50,
      purchasePrice: 30,
    );
    final earlierBatch = Batch(
      id: 'b2',
      medicineId: 'm1',
      batchNumber: 'EARLY',
      expiryDate: now.add(const Duration(days: 20)),
      quantityUnits: 15,
      purchasePrice: 30,
    );
    final laterBatch = Batch(
      id: 'b3',
      medicineId: 'm1',
      batchNumber: 'LATE',
      expiryDate: now.add(const Duration(days: 200)),
      quantityUnits: 40,
      purchasePrice: 30,
    );

    final batches = [expiredBatch, laterBatch, earlierBatch];

    // Expired stock is never counted as sellable
    expect(StockRules.sellableStockUnits(batches, now), 55);
    expect(StockRules.totalStockUnits(batches), 105);

    // FEFO allocates from earlierBatch first, skipping expiredBatch
    final allocation = StockRules.allocateFEFO(
      batches: batches,
      requestedUnits: 20,
      now: now,
    );
    expect(allocation[earlierBatch], 15);
    expect(allocation[laterBatch], 5);
    expect(allocation.containsKey(expiredBatch), isFalse);

    // Past expiry date rejected for new batch
    expect(StockRules.isValidBatchExpiry(now.subtract(const Duration(days: 1)), now), isFalse);
    expect(StockRules.isValidBatchExpiry(now.add(const Duration(days: 10)), now), isTrue);

    // Cannot edit units or delete medicine while stock > 0
    expect(StockRules.canEditUnitsPerPack(batches), isFalse);
    expect(StockRules.canDeleteMedicine(batches), isFalse);
    expect(StockRules.canDeleteMedicine([]), isTrue);
  });

  test('BillingViewModel accepts optional customer name and defaults to Walk-in Customer', () {
    final billing = BillingViewModel(billingRepository: MockBillingRepository());
    expect(billing.displayCustomerName, 'Walk-in Customer');

    billing.setCustomerName('  Tariq Ali  ');
    expect(billing.displayCustomerName, 'Tariq Ali');

    billing.clearCart();
    expect(billing.displayCustomerName, 'Walk-in Customer');
  });

  testWidgets('First-run setup screen displays store header and owner form', (WidgetTester tester) async {
    final inventoryRepo = MockInventoryRepository();
    final billingRepo = MockBillingRepository();
    final supplierRepo = MockSupplierRepository();
    final prescriptionRepo = MockPrescriptionRepository();
    final financeRepo = MockFinanceRepository();
    final staffRepo = MockStaffRepository();
    final settingsRepo = MockSettingsRepository();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => AuthViewModel(
              staffRepository: staffRepo,
              settingsRepository: settingsRepo,
            ),
          ),
          ChangeNotifierProvider(create: (_) => InventoryViewModel(inventoryRepository: inventoryRepo)),
          ChangeNotifierProvider(create: (_) => BillingViewModel(billingRepository: billingRepo)),
          ChangeNotifierProvider(create: (_) => SupplierViewModel(supplierRepository: supplierRepo)),
          ChangeNotifierProvider(create: (_) => PrescriptionViewModel(prescriptionRepository: prescriptionRepo)),
          ChangeNotifierProvider(create: (_) => FinanceViewModel(financeRepository: financeRepo)),
          ChangeNotifierProvider(create: (_) => ReportsViewModel()),
          ChangeNotifierProvider(
            create: (_) => SettingsViewModel(
              settingsRepository: settingsRepo,
              staffRepository: staffRepo,
            ),
          ),
        ],
        child: const TariqMedicalStoreApp(),
      ),
    );

    expect(find.text('Tariq Medical Store'), findsOneWidget);
    expect(find.text('Main Bazaar, Hujra Shah Muqeem'), findsOneWidget);
    expect(find.text('First-Time Setup: Owner Account'), findsOneWidget);
  });

  test('Firestore models round-trip cleanly via toMap and fromMap', () {
    const med = Medicine(
      id: 'med-1',
      name: 'Panadol 500mg',
      genericName: 'Paracetamol',
      categoryId: 'cat-1',
      company: 'GSK',
      form: DosageForm.tablet,
      packType: PackType.strip,
      unitsPerPack: 10,
      salePrice: 40,
      loosePrice: 4,
      minimumStockPacks: 20,
      barcode: '123456',
      isControlled: false,
      isLooseEnabled: true,
    );
    final medRoundTrip = Medicine.fromMap(med.toMap());
    expect(medRoundTrip.id, 'med-1');
    expect(medRoundTrip.form, DosageForm.tablet);
    expect(medRoundTrip.packType, PackType.strip);
    expect(medRoundTrip.salePrice, 40.0);

    final sale = Sale(
      id: 'sale-1',
      invoiceNumber: 'INV-1001',
      date: DateTime(2026, 12, 10, 9, 30),
      customerName: 'Ahmed',
      items: const [
        SaleItem(
          medicineId: 'med-1',
          medicineName: 'Panadol 500mg',
          genericName: 'Paracetamol',
          isLoose: false,
          quantity: 2,
          unitsPerPack: 10,
          unitPrice: 40,
          lineTotal: 80,
          batchAllocations: {'bat-1': 20},
        ),
      ],
      subtotal: 80,
      netTotal: 80,
      paymentMethod: PaymentMethod.split,
      splitPayment: const SplitPaymentDetails(cashAmount: 50, cardAmount: 30),
      staffId: 'owner-1',
      staffName: 'Tariq Mahmood',
    );
    final saleRoundTrip = Sale.fromMap(sale.toMap());
    expect(saleRoundTrip.invoiceNumber, 'INV-1001');
    expect(saleRoundTrip.paymentMethod, PaymentMethod.split);
    expect(saleRoundTrip.splitPayment?.cardAmount, 30.0);
    expect(saleRoundTrip.items.first.batchAllocations['bat-1'], 20);

    const user = User(
      id: 'owner-1',
      name: 'Tariq',
      username: 'owner',
      password: 'secret',
      role: UserRole.owner,
      recoveryCode: 'ABCD-EFGH-2345',
    );
    final userRoundTrip = User.fromMap(user.toMap());
    expect(userRoundTrip.role, UserRole.owner);
    expect(userRoundTrip.recoveryCode, 'ABCD-EFGH-2345');

    const settings = StoreSettings(isFirstRunCompleted: true, nearExpiryDays: 45);
    final settingsRoundTrip = StoreSettings.fromMap(settings.toMap());
    expect(settingsRoundTrip.isFirstRunCompleted, isTrue);
    expect(settingsRoundTrip.nearExpiryDays, 45);

    final reg = CashRegister(
      id: 'reg-1',
      openingTime: DateTime(2026, 12, 10, 8, 0),
      openingCash: 5000,
      openedBy: 'Tariq',
    );
    final regRoundTrip = CashRegister.fromMap(reg.toMap());
    expect(regRoundTrip.openingCash, 5000.0);
    expect(regRoundTrip.isOpen, isTrue);
  });

  test('DemoData and Repositories cover all 20 Firestore collections', () {
    expect(FirestoreCollections.allCollections.length, 20);
    expect(DemoData.categories, isNotEmpty);
    expect(DemoData.medicines, isNotEmpty);
    expect(DemoData.batches, isNotEmpty);
    expect(DemoData.stockAdjustments, isNotEmpty);
    expect(DemoData.sales, isNotEmpty);
    expect(DemoData.heldBills, isNotEmpty);
    expect(DemoData.saleReturns, isNotEmpty);
    expect(DemoData.suppliers, isNotEmpty);
    expect(DemoData.supplierLedgerEntries, isNotEmpty);
    expect(DemoData.purchaseOrders, isNotEmpty);
    expect(DemoData.purchaseReturns, isNotEmpty);
    expect(DemoData.doctors, isNotEmpty);
    expect(DemoData.prescriptions, isNotEmpty);
    expect(DemoData.controlledEntries, isNotEmpty);
    expect(DemoData.expenses, isNotEmpty);
    expect(DemoData.dailyClosings, isNotEmpty);
    expect(DemoData.activityLogs, isNotEmpty);
  });

  test('MVVM ViewModels handle login errors, split payment guard, and duplicate staff', () {
    final staffRepo = MockStaffRepository();
    final settingsRepo = MockSettingsRepository();
    final authVm = AuthViewModel(
      staffRepository: staffRepo,
      settingsRepository: settingsRepo,
    );

    expect(authVm.login('unknown', '123'), isFalse);
    expect(authVm.hasError, isTrue);
    expect(authVm.errorMessage, isNotNull);

    authVm.clearError();
    expect(authVm.hasError, isFalse);

    final settingsVm = SettingsViewModel(
      settingsRepository: settingsRepo,
      staffRepository: staffRepo,
    );
    expect(
      settingsVm.saveStaff(
        name: 'Ali Raza',
        username: 'ali',
        password: '123',
        role: UserRole.staff,
        phone: '0300-1111111',
        isActive: true,
      ),
      isTrue,
    );
    expect(
      settingsVm.saveStaff(
        name: 'Duplicate Ali',
        username: 'ALI',
        password: '456',
        role: UserRole.staff,
        phone: '0300-2222222',
        isActive: true,
      ),
      isFalse,
    );
    expect(settingsVm.errorMessage, contains('already exists'));

    final invVm = InventoryViewModel(inventoryRepository: MockInventoryRepository());
    final rxVm = PrescriptionViewModel(
      prescriptionRepository: MockPrescriptionRepository(),
    );
    final billingVm = BillingViewModel(billingRepository: MockBillingRepository());
    invVm.addMedicine(
      const Medicine(
        id: 'm1',
        name: 'Panadol',
        genericName: 'Paracetamol',
        categoryId: 'cat-1',
        company: 'GSK',
        form: DosageForm.tablet,
        packType: PackType.strip,
        unitsPerPack: 10,
        salePrice: 100,
        loosePrice: 10,
        minimumStockPacks: 5,
        barcode: '111',
      ),
    );
    invVm.addBatch(
      Batch(
        id: 'b1',
        medicineId: 'm1',
        batchNumber: 'B1',
        expiryDate: DateTime.now().add(const Duration(days: 60)),
        quantityUnits: 50,
        purchasePrice: 70,
      ),
    );
    billingVm.addItem(
      medicine: invVm.getMedicineById('m1')!,
      isLoose: false,
      quantity: 1,
      inventoryViewModel: invVm,
    );
    final failedSale = billingVm.validateAndCompletePayment(
      method: PaymentMethod.split,
      splitCash: 40,
      splitCard: 20,
      staffId: 's1',
      staffName: 'Ali',
      inventoryViewModel: invVm,
      prescriptionViewModel: rxVm,
    );
    expect(failedSale, isNull);
    expect(billingVm.errorMessage, contains('at least the net total'));
  });
}
