import '../core/stock_rules.dart';
import '../data/models/medicine_model.dart';
import '../data/models/prescription_model.dart';
import '../data/models/sale_model.dart';
import '../data/repositories/billing_repository.dart';
import 'base_view_model.dart';
import 'inventory_view_model.dart';
import 'prescription_view_model.dart';

/// ViewModel handling active POS cart, payment validation, FEFO checkout,
/// held bills, sales history, and sales returns.
class BillingViewModel extends BaseViewModel {
  final BillingRepository _billingRepository;

  final List<SaleItem> _cartItems = [];
  String _customerName = '';
  double _discount = 0.0;
  double _cashTendered = 0.0;
  PaymentMethod _selectedPaymentMethod = PaymentMethod.cash;
  SplitPaymentDetails _splitPaymentDetails = const SplitPaymentDetails();

  BillingViewModel({required BillingRepository billingRepository})
    : _billingRepository = billingRepository;

  List<SaleItem> get cartItems => List.unmodifiable(_cartItems);
  String get customerName => _customerName;
  String get displayCustomerName => _customerName.trim().isNotEmpty
      ? _customerName.trim()
      : 'Walk-in Customer';
  double get discount => _discount;
  double get cashTendered => _cashTendered;
  PaymentMethod get selectedPaymentMethod => _selectedPaymentMethod;
  SplitPaymentDetails get splitPaymentDetails => _splitPaymentDetails;

  double get subtotal =>
      _cartItems.fold(0.0, (sum, item) => sum + item.lineTotal);
  double get netTotal => (subtotal - _discount).clamp(0.0, double.infinity);
  double get changeAmount =>
      (_cashTendered - netTotal).clamp(0.0, double.infinity);

  void setCustomerName(String name) {
    _customerName = name;
    notifyListenersSafely();
  }

  void setDiscount(double discount) {
    _discount = discount.clamp(0.0, subtotal);
    notifyListenersSafely();
  }

  void setCashTendered(double amount) {
    _cashTendered = amount;
    notifyListenersSafely();
  }

  void setPaymentMethod(PaymentMethod method) {
    _selectedPaymentMethod = method;
    clearError();
    notifyListenersSafely();
  }

  void setSplitPaymentDetails(SplitPaymentDetails split) {
    _splitPaymentDetails = split;
    notifyListenersSafely();
  }

  /// Add or increment item in cart with sellable stock guard.
  String? addItem({
    required Medicine medicine,
    required bool isLoose,
    required int quantity,
    required InventoryViewModel inventoryViewModel,
  }) {
    final requestedSmallestUnits = isLoose
        ? quantity
        : (quantity * medicine.unitsPerPack);
    final availableUnits = inventoryViewModel.getSellableUnits(medicine.id);

    final existingUnitsInCart = _cartItems
        .where((item) => item.medicineId == medicine.id)
        .fold(0, (sum, item) => sum + item.totalSmallestUnits);

    if (existingUnitsInCart + requestedSmallestUnits > availableUnits) {
      return 'Insufficient stock. Available: $availableUnits units.';
    }

    final unitPrice = isLoose ? medicine.loosePrice : medicine.salePrice;
    final lineTotal = unitPrice * quantity;

    final existingIdx = _cartItems.indexWhere(
      (item) => item.medicineId == medicine.id && item.isLoose == isLoose,
    );

    if (existingIdx != -1) {
      final existing = _cartItems[existingIdx];
      final newQty = existing.quantity + quantity;
      _cartItems[existingIdx] = SaleItem(
        medicineId: medicine.id,
        medicineName: medicine.name,
        genericName: medicine.genericName,
        isLoose: isLoose,
        quantity: newQty,
        unitsPerPack: medicine.unitsPerPack,
        unitPrice: unitPrice,
        lineTotal: unitPrice * newQty,
      );
    } else {
      _cartItems.add(
        SaleItem(
          medicineId: medicine.id,
          medicineName: medicine.name,
          genericName: medicine.genericName,
          isLoose: isLoose,
          quantity: quantity,
          unitsPerPack: medicine.unitsPerPack,
          unitPrice: unitPrice,
          lineTotal: lineTotal,
        ),
      );
    }

    notifyListenersSafely();
    return null;
  }

  void updateItemQuantity(
    int index,
    int newQuantity,
    InventoryViewModel inventoryViewModel,
  ) {
    if (index >= 0 && index < _cartItems.length) {
      if (newQuantity <= 0) {
        _cartItems.removeAt(index);
      } else {
        final item = _cartItems[index];
        final lineTotal = item.unitPrice * newQuantity;
        _cartItems[index] = SaleItem(
          medicineId: item.medicineId,
          medicineName: item.medicineName,
          genericName: item.genericName,
          isLoose: item.isLoose,
          quantity: newQuantity,
          unitsPerPack: item.unitsPerPack,
          unitPrice: item.unitPrice,
          lineTotal: lineTotal,
        );
      }
      notifyListenersSafely();
    }
  }

  void removeItem(int index) {
    if (index >= 0 && index < _cartItems.length) {
      _cartItems.removeAt(index);
      notifyListenersSafely();
    }
  }

  void clearCart() {
    _cartItems.clear();
    _customerName = '';
    _discount = 0.0;
    _cashTendered = 0.0;
    _selectedPaymentMethod = PaymentMethod.cash;
    _splitPaymentDetails = const SplitPaymentDetails();
    clearError();
    notifyListenersSafely();
  }

  /// Validates split/cash payment rules inside ViewModel and completes checkout.
  Sale? validateAndCompletePayment({
    required PaymentMethod method,
    required double splitCash,
    required double splitCard,
    required String staffId,
    required String staffName,
    required InventoryViewModel inventoryViewModel,
    required PrescriptionViewModel prescriptionViewModel,
  }) {
    if (_cartItems.isEmpty) {
      setError('Cannot finalize an empty bill.');
      return null;
    }

    setPaymentMethod(method);

    if (method == PaymentMethod.split) {
      if ((splitCash + splitCard) < netTotal) {
        setError(
          'Cash and Card amounts must sum to at least the net total.',
        );
        return null;
      }
      setSplitPaymentDetails(
        SplitPaymentDetails(cashAmount: splitCash, cardAmount: splitCard),
      );
    }

    return finalizeSale(
      staffId: staffId,
      staffName: staffName,
      inventoryViewModel: inventoryViewModel,
      prescriptionViewModel: prescriptionViewModel,
    );
  }

  /// Complete and finalize sale with FEFO deduction & controlled-drug logging.
  Sale? finalizeSale({
    required String staffId,
    required String staffName,
    required InventoryViewModel inventoryViewModel,
    required PrescriptionViewModel prescriptionViewModel,
  }) {
    if (_cartItems.isEmpty) return null;

    final invoiceNumber =
        'INV-${1000 + _billingRepository.getNextInvoiceSequence()}';
    double estimatedCost = 0.0;

    final finalItems = <SaleItem>[];

    for (final item in _cartItems) {
      final batches = inventoryViewModel.getBatchesForMedicine(item.medicineId);
      final allocation = StockRules.allocateFEFO(
        batches: batches,
        requestedUnits: item.totalSmallestUnits,
      );

      final batchAllocMap = <String, int>{};
      for (final entry in allocation.entries) {
        batchAllocMap[entry.key.id] = entry.value;
        final newBatchQty = entry.key.quantityUnits - entry.value;
        inventoryViewModel.updateBatch(
          entry.key.copyWith(quantityUnits: newBatchQty),
        );

        final packFraction = entry.value / item.unitsPerPack;
        estimatedCost += packFraction * entry.key.purchasePrice;
      }

      finalItems.add(
        SaleItem(
          medicineId: item.medicineId,
          medicineName: item.medicineName,
          genericName: item.genericName,
          isLoose: item.isLoose,
          quantity: item.quantity,
          unitsPerPack: item.unitsPerPack,
          unitPrice: item.unitPrice,
          lineTotal: item.lineTotal,
          batchAllocations: batchAllocMap,
        ),
      );

      final med = inventoryViewModel.getMedicineById(item.medicineId);
      if (med != null && med.isControlled) {
        prescriptionViewModel.addControlledEntry(
          ControlledDrugEntry(
            id: 'ctrl-${DateTime.now().millisecondsSinceEpoch}',
            date: DateTime.now(),
            medicineId: med.id,
            medicineName: med.name,
            patientName: _customerName.trim().isNotEmpty
                ? _customerName.trim()
                : 'Walk-in Patient',
            doctorName: 'Prescription Doctor',
            prescriptionNumber: invoiceNumber,
            quantityDispensed: item.totalSmallestUnits,
            remainingStockUnits: inventoryViewModel.getSellableUnits(med.id),
            pharmacistName: staffName,
          ),
        );
      }
    }

    final sale = Sale(
      id: 'sale-${DateTime.now().millisecondsSinceEpoch}',
      invoiceNumber: invoiceNumber,
      date: DateTime.now(),
      customerName: displayCustomerName,
      items: finalItems,
      subtotal: subtotal,
      discount: _discount,
      netTotal: netTotal,
      paymentMethod: _selectedPaymentMethod,
      splitPayment: _selectedPaymentMethod == PaymentMethod.split
          ? _splitPaymentDetails
          : null,
      cashTendered: _cashTendered,
      changeAmount: changeAmount,
      staffId: staffId,
      staffName: staffName,
      estimatedCost: estimatedCost,
    );

    _billingRepository.addSale(sale);
    clearCart();
    return sale;
  }

  // --- Held Bills ---
  List<HeldBill> get heldBills => _billingRepository.getHeldBills();

  void holdCurrentBill() {
    if (_cartItems.isEmpty) return;
    final held = HeldBill(
      id: 'held-${DateTime.now().millisecondsSinceEpoch}',
      customerName: displayCustomerName,
      items: List.from(_cartItems),
      discount: _discount,
      timestamp: DateTime.now(),
    );
    _billingRepository.addHeldBill(held);
    clearCart();
  }

  void restoreHeldBill(HeldBill bill) {
    _cartItems.clear();
    _cartItems.addAll(bill.items);
    _customerName = bill.customerName == 'Walk-in Customer'
        ? ''
        : bill.customerName;
    _discount = bill.discount;
    _billingRepository.removeHeldBill(bill.id);
    notifyListenersSafely();
  }

  void removeHeldBill(String id) {
    _billingRepository.removeHeldBill(id);
    notifyListenersSafely();
  }

  // --- Sales History & Returns ---
  List<Sale> get sales => _billingRepository.getSales();

  Sale? getSaleById(String id) => _billingRepository.getSaleById(id);

  Sale? getSaleByInvoiceNumber(String inv) =>
      _billingRepository.getSaleByInvoiceNumber(inv);

  List<SaleReturn> get returns => _billingRepository.getReturns();

  void processReturn({
    required String invoiceNumber,
    required String customerName,
    required List<SaleReturnItem> items,
    required double totalRefund,
    required String reason,
    required String refundMethod,
    required InventoryViewModel inventoryViewModel,
  }) {
    final retNumber =
        'RET-${3000 + _billingRepository.getNextReturnSequence()}';
    final saleReturn = SaleReturn(
      id: 'ret-${DateTime.now().millisecondsSinceEpoch}',
      returnNumber: retNumber,
      invoiceNumber: invoiceNumber,
      date: DateTime.now(),
      customerName: customerName,
      items: items,
      totalRefund: totalRefund,
      reason: reason,
      refundMethod: refundMethod,
    );
    _billingRepository.addReturn(saleReturn);

    for (final rItem in items) {
      final batches = inventoryViewModel.getBatchesForMedicine(
        rItem.medicineId,
      );
      if (batches.isNotEmpty) {
        final batch = batches.first;
        final med = inventoryViewModel.getMedicineById(rItem.medicineId);
        final units = rItem.isLoose
            ? rItem.returnQuantity
            : (rItem.returnQuantity * (med?.unitsPerPack ?? 1));
        inventoryViewModel.updateBatch(
          batch.copyWith(quantityUnits: batch.quantityUnits + units),
        );
      }
    }

    notifyListenersSafely();
  }

  void loadDemoData() {
    _billingRepository.loadDemoData();
    notifyListenersSafely();
  }

  void clearData() {
    _billingRepository.clearData();
    clearCart();
  }
}
