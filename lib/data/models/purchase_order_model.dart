import '../firebase/firestore_collections.dart';

enum POStatus {
  draft('Draft'),
  sent('Sent'),
  received('Received'),
  cancelled('Cancelled');

  final String label;
  const POStatus(this.label);
}

class POLineItem {
  final String medicineId;
  final String medicineName;
  final int packQuantity;
  final double purchasePricePerPack;

  const POLineItem({
    required this.medicineId,
    required this.medicineName,
    required this.packQuantity,
    required this.purchasePricePerPack,
  });

  double get lineTotal => packQuantity * purchasePricePerPack;

  Map<String, dynamic> toMap() => {
    'medicineId': medicineId,
    'medicineName': medicineName,
    'packQuantity': packQuantity,
    'purchasePricePerPack': purchasePricePerPack,
  };

  factory POLineItem.fromMap(Map<String, dynamic> map) {
    return POLineItem(
      medicineId: map['medicineId']?.toString() ?? '',
      medicineName: map['medicineName']?.toString() ?? '',
      packQuantity: FirestoreParsers.parseInt(map['packQuantity']),
      purchasePricePerPack: FirestoreParsers.parseDouble(
        map['purchasePricePerPack'],
      ),
    );
  }
}

class PurchaseOrder {
  final String id;
  final String poNumber; // e.g. PO-2001
  final String supplierId;
  final String supplierName;
  final DateTime orderDate;
  final DateTime? expectedDeliveryDate;
  final POStatus status;
  final List<POLineItem> items;
  final double totalAmount;
  final String notes;

  const PurchaseOrder({
    required this.id,
    required this.poNumber,
    required this.supplierId,
    required this.supplierName,
    required this.orderDate,
    this.expectedDeliveryDate,
    required this.status,
    required this.items,
    required this.totalAmount,
    this.notes = '',
  });

  PurchaseOrder copyWith({
    String? id,
    String? poNumber,
    String? supplierId,
    String? supplierName,
    DateTime? orderDate,
    DateTime? expectedDeliveryDate,
    POStatus? status,
    List<POLineItem>? items,
    double? totalAmount,
    String? notes,
  }) {
    return PurchaseOrder(
      id: id ?? this.id,
      poNumber: poNumber ?? this.poNumber,
      supplierId: supplierId ?? this.supplierId,
      supplierName: supplierName ?? this.supplierName,
      orderDate: orderDate ?? this.orderDate,
      expectedDeliveryDate: expectedDeliveryDate ?? this.expectedDeliveryDate,
      status: status ?? this.status,
      items: items ?? this.items,
      totalAmount: totalAmount ?? this.totalAmount,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'poNumber': poNumber,
    'supplierId': supplierId,
    'supplierName': supplierName,
    'orderDate': FirestoreParsers.toTimestamp(orderDate),
    'expectedDeliveryDate': FirestoreParsers.toNullableTimestamp(
      expectedDeliveryDate,
    ),
    'status': status.name,
    'items': items.map((e) => e.toMap()).toList(),
    'totalAmount': totalAmount,
    'notes': notes,
  };

  factory PurchaseOrder.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawItems = map['items'] as List? ?? const [];
    return PurchaseOrder(
      id: id ?? map['id']?.toString() ?? '',
      poNumber: map['poNumber']?.toString() ?? '',
      supplierId: map['supplierId']?.toString() ?? '',
      supplierName: map['supplierName']?.toString() ?? '',
      orderDate: FirestoreParsers.parseDate(map['orderDate']),
      expectedDeliveryDate: FirestoreParsers.parseNullableDate(
        map['expectedDeliveryDate'],
      ),
      status: FirestoreParsers.parseEnum(
        POStatus.values,
        map['status'],
        POStatus.draft,
      ),
      items: rawItems
          .whereType<Map>()
          .map((m) => POLineItem.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      totalAmount: FirestoreParsers.parseDouble(map['totalAmount']),
      notes: map['notes']?.toString() ?? '',
    );
  }
}

class PurchaseReturn {
  final String id;
  final String returnNumber; // e.g. PR-3001
  final String supplierId;
  final String supplierName;
  final String medicineId;
  final String medicineName;
  final String batchNumber;
  final int packQuantity;
  final double unitPrice;
  final double totalAmount;
  final String reason;
  final DateTime date;

  const PurchaseReturn({
    required this.id,
    required this.returnNumber,
    required this.supplierId,
    required this.supplierName,
    required this.medicineId,
    required this.medicineName,
    required this.batchNumber,
    required this.packQuantity,
    required this.unitPrice,
    required this.totalAmount,
    required this.reason,
    required this.date,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'returnNumber': returnNumber,
    'supplierId': supplierId,
    'supplierName': supplierName,
    'medicineId': medicineId,
    'medicineName': medicineName,
    'batchNumber': batchNumber,
    'packQuantity': packQuantity,
    'unitPrice': unitPrice,
    'totalAmount': totalAmount,
    'reason': reason,
    'date': FirestoreParsers.toTimestamp(date),
  };

  factory PurchaseReturn.fromMap(Map<String, dynamic> map, {String? id}) {
    return PurchaseReturn(
      id: id ?? map['id']?.toString() ?? '',
      returnNumber: map['returnNumber']?.toString() ?? '',
      supplierId: map['supplierId']?.toString() ?? '',
      supplierName: map['supplierName']?.toString() ?? '',
      medicineId: map['medicineId']?.toString() ?? '',
      medicineName: map['medicineName']?.toString() ?? '',
      batchNumber: map['batchNumber']?.toString() ?? '',
      packQuantity: FirestoreParsers.parseInt(map['packQuantity']),
      unitPrice: FirestoreParsers.parseDouble(map['unitPrice']),
      totalAmount: FirestoreParsers.parseDouble(map['totalAmount']),
      reason: map['reason']?.toString() ?? '',
      date: FirestoreParsers.parseDate(map['date']),
    );
  }
}
