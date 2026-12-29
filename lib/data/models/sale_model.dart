import '../firebase/firestore_collections.dart';

enum PaymentMethod {
  cash('Cash'),
  card('Card'),
  split('Split Payment');

  final String label;
  const PaymentMethod(this.label);
}

class SplitPaymentDetails {
  final double cashAmount;
  final double cardAmount;

  const SplitPaymentDetails({this.cashAmount = 0.0, this.cardAmount = 0.0});

  double get total => cashAmount + cardAmount;

  Map<String, dynamic> toMap() => {
    'cashAmount': cashAmount,
    'cardAmount': cardAmount,
  };

  factory SplitPaymentDetails.fromMap(Map<String, dynamic> map) {
    return SplitPaymentDetails(
      cashAmount: FirestoreParsers.parseDouble(map['cashAmount']),
      cardAmount: FirestoreParsers.parseDouble(map['cardAmount']),
    );
  }
}

class SaleItem {
  final String medicineId;
  final String medicineName;
  final String genericName;
  final bool isLoose;
  final int quantity; // Number of packs or number of loose units
  final int unitsPerPack;
  final double unitPrice;
  final double lineTotal;
  final Map<String, int> batchAllocations; // batchId -> units taken

  const SaleItem({
    required this.medicineId,
    required this.medicineName,
    required this.genericName,
    required this.isLoose,
    required this.quantity,
    required this.unitsPerPack,
    required this.unitPrice,
    required this.lineTotal,
    this.batchAllocations = const {},
  });

  int get totalSmallestUnits => isLoose ? quantity : (quantity * unitsPerPack);

  Map<String, dynamic> toMap() => {
    'medicineId': medicineId,
    'medicineName': medicineName,
    'genericName': genericName,
    'isLoose': isLoose,
    'quantity': quantity,
    'unitsPerPack': unitsPerPack,
    'unitPrice': unitPrice,
    'lineTotal': lineTotal,
    'batchAllocations': batchAllocations,
  };

  factory SaleItem.fromMap(Map<String, dynamic> map) {
    final rawAlloc = map['batchAllocations'];
    final alloc = <String, int>{};
    if (rawAlloc is Map) {
      for (final e in rawAlloc.entries) {
        alloc[e.key.toString()] = FirestoreParsers.parseInt(e.value);
      }
    }
    return SaleItem(
      medicineId: map['medicineId']?.toString() ?? '',
      medicineName: map['medicineName']?.toString() ?? '',
      genericName: map['genericName']?.toString() ?? '',
      isLoose: FirestoreParsers.parseBool(map['isLoose']),
      quantity: FirestoreParsers.parseInt(map['quantity']),
      unitsPerPack: FirestoreParsers.parseInt(map['unitsPerPack'], fallback: 1),
      unitPrice: FirestoreParsers.parseDouble(map['unitPrice']),
      lineTotal: FirestoreParsers.parseDouble(map['lineTotal']),
      batchAllocations: alloc,
    );
  }
}

class Sale {
  final String id;
  final String invoiceNumber; // e.g. INV-1001
  final DateTime date;
  final String customerName;
  final List<SaleItem> items;
  final double subtotal;
  final double discount; // Flat discount
  final double netTotal;
  final PaymentMethod paymentMethod;
  final SplitPaymentDetails? splitPayment;
  final double cashTendered;
  final double changeAmount;
  final String staffId;
  final String staffName;
  final double estimatedCost; // For profit calculation (Owner only)

  const Sale({
    required this.id,
    required this.invoiceNumber,
    required this.date,
    this.customerName = 'Walk-in Customer',
    required this.items,
    required this.subtotal,
    this.discount = 0.0,
    required this.netTotal,
    required this.paymentMethod,
    this.splitPayment,
    this.cashTendered = 0.0,
    this.changeAmount = 0.0,
    required this.staffId,
    required this.staffName,
    this.estimatedCost = 0.0,
  });

  double get profit => (netTotal - estimatedCost).clamp(0, double.infinity);

  Map<String, dynamic> toMap() => {
    'id': id,
    'invoiceNumber': invoiceNumber,
    'date': FirestoreParsers.toTimestamp(date),
    'customerName': customerName,
    'items': items.map((e) => e.toMap()).toList(),
    'subtotal': subtotal,
    'discount': discount,
    'netTotal': netTotal,
    'paymentMethod': paymentMethod.name,
    'splitPayment': splitPayment?.toMap(),
    'cashTendered': cashTendered,
    'changeAmount': changeAmount,
    'staffId': staffId,
    'staffName': staffName,
    'estimatedCost': estimatedCost,
  };

  factory Sale.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawItems = map['items'] as List? ?? const [];
    final rawSplit = map['splitPayment'];
    return Sale(
      id: id ?? map['id']?.toString() ?? '',
      invoiceNumber: map['invoiceNumber']?.toString() ?? '',
      date: FirestoreParsers.parseDate(map['date']),
      customerName: map['customerName']?.toString() ?? 'Walk-in Customer',
      items: rawItems
          .whereType<Map>()
          .map((m) => SaleItem.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      subtotal: FirestoreParsers.parseDouble(map['subtotal']),
      discount: FirestoreParsers.parseDouble(map['discount']),
      netTotal: FirestoreParsers.parseDouble(map['netTotal']),
      paymentMethod: FirestoreParsers.parseEnum(
        PaymentMethod.values,
        map['paymentMethod'],
        PaymentMethod.cash,
      ),
      splitPayment: rawSplit is Map
          ? SplitPaymentDetails.fromMap(Map<String, dynamic>.from(rawSplit))
          : null,
      cashTendered: FirestoreParsers.parseDouble(map['cashTendered']),
      changeAmount: FirestoreParsers.parseDouble(map['changeAmount']),
      staffId: map['staffId']?.toString() ?? '',
      staffName: map['staffName']?.toString() ?? '',
      estimatedCost: FirestoreParsers.parseDouble(map['estimatedCost']),
    );
  }
}

class HeldBill {
  final String id;
  final String customerName;
  final List<SaleItem> items;
  final double discount;
  final DateTime timestamp;

  const HeldBill({
    required this.id,
    required this.customerName,
    required this.items,
    this.discount = 0.0,
    required this.timestamp,
  });

  double get subtotal => items.fold(0.0, (sum, item) => sum + item.lineTotal);
  double get netTotal => (subtotal - discount).clamp(0, double.infinity);

  Map<String, dynamic> toMap() => {
    'id': id,
    'customerName': customerName,
    'items': items.map((e) => e.toMap()).toList(),
    'discount': discount,
    'timestamp': FirestoreParsers.toTimestamp(timestamp),
  };

  factory HeldBill.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawItems = map['items'] as List? ?? const [];
    return HeldBill(
      id: id ?? map['id']?.toString() ?? '',
      customerName: map['customerName']?.toString() ?? 'Walk-in Customer',
      items: rawItems
          .whereType<Map>()
          .map((m) => SaleItem.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      discount: FirestoreParsers.parseDouble(map['discount']),
      timestamp: FirestoreParsers.parseDate(map['timestamp']),
    );
  }
}

class SaleReturnItem {
  final String medicineId;
  final String medicineName;
  final bool isLoose;
  final int returnQuantity;
  final double unitPrice;
  final double refundAmount;

  const SaleReturnItem({
    required this.medicineId,
    required this.medicineName,
    required this.isLoose,
    required this.returnQuantity,
    required this.unitPrice,
    required this.refundAmount,
  });

  Map<String, dynamic> toMap() => {
    'medicineId': medicineId,
    'medicineName': medicineName,
    'isLoose': isLoose,
    'returnQuantity': returnQuantity,
    'unitPrice': unitPrice,
    'refundAmount': refundAmount,
  };

  factory SaleReturnItem.fromMap(Map<String, dynamic> map) {
    return SaleReturnItem(
      medicineId: map['medicineId']?.toString() ?? '',
      medicineName: map['medicineName']?.toString() ?? '',
      isLoose: FirestoreParsers.parseBool(map['isLoose']),
      returnQuantity: FirestoreParsers.parseInt(map['returnQuantity']),
      unitPrice: FirestoreParsers.parseDouble(map['unitPrice']),
      refundAmount: FirestoreParsers.parseDouble(map['refundAmount']),
    );
  }
}

class SaleReturn {
  final String id;
  final String returnNumber; // e.g. RET-3001
  final String invoiceNumber;
  final DateTime date;
  final String customerName;
  final List<SaleReturnItem> items;
  final double totalRefund;
  final String reason;
  final String refundMethod; // Cash or Credit Adjustment

  const SaleReturn({
    required this.id,
    required this.returnNumber,
    required this.invoiceNumber,
    required this.date,
    required this.customerName,
    required this.items,
    required this.totalRefund,
    required this.reason,
    required this.refundMethod,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'returnNumber': returnNumber,
    'invoiceNumber': invoiceNumber,
    'date': FirestoreParsers.toTimestamp(date),
    'customerName': customerName,
    'items': items.map((e) => e.toMap()).toList(),
    'totalRefund': totalRefund,
    'reason': reason,
    'refundMethod': refundMethod,
  };

  factory SaleReturn.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawItems = map['items'] as List? ?? const [];
    return SaleReturn(
      id: id ?? map['id']?.toString() ?? '',
      returnNumber: map['returnNumber']?.toString() ?? '',
      invoiceNumber: map['invoiceNumber']?.toString() ?? '',
      date: FirestoreParsers.parseDate(map['date']),
      customerName: map['customerName']?.toString() ?? 'Walk-in Customer',
      items: rawItems
          .whereType<Map>()
          .map((m) => SaleReturnItem.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      totalRefund: FirestoreParsers.parseDouble(map['totalRefund']),
      reason: map['reason']?.toString() ?? '',
      refundMethod: map['refundMethod']?.toString() ?? 'Cash',
    );
  }
}
