import '../firebase/firestore_collections.dart';

class Doctor {
  final String id;
  final String name;
  final String clinicHospital;
  final String phone;
  final String licenseNumber; // PMDC number

  const Doctor({
    required this.id,
    required this.name,
    required this.clinicHospital,
    this.phone = '',
    this.licenseNumber = '',
  });

  Doctor copyWith({
    String? id,
    String? name,
    String? clinicHospital,
    String? phone,
    String? licenseNumber,
  }) {
    return Doctor(
      id: id ?? this.id,
      name: name ?? this.name,
      clinicHospital: clinicHospital ?? this.clinicHospital,
      phone: phone ?? this.phone,
      licenseNumber: licenseNumber ?? this.licenseNumber,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'clinicHospital': clinicHospital,
    'phone': phone,
    'licenseNumber': licenseNumber,
  };

  factory Doctor.fromMap(Map<String, dynamic> map, {String? id}) {
    return Doctor(
      id: id ?? map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      clinicHospital: map['clinicHospital']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
      licenseNumber: map['licenseNumber']?.toString() ?? '',
    );
  }
}

class PrescriptionMedicineItem {
  final String medicineId;
  final String medicineName;
  final String dosage; // e.g. 1-0-1 after food
  final int durationDays;
  final int quantity;

  const PrescriptionMedicineItem({
    required this.medicineId,
    required this.medicineName,
    required this.dosage,
    required this.durationDays,
    required this.quantity,
  });

  Map<String, dynamic> toMap() => {
    'medicineId': medicineId,
    'medicineName': medicineName,
    'dosage': dosage,
    'durationDays': durationDays,
    'quantity': quantity,
  };

  factory PrescriptionMedicineItem.fromMap(Map<String, dynamic> map) {
    return PrescriptionMedicineItem(
      medicineId: map['medicineId']?.toString() ?? '',
      medicineName: map['medicineName']?.toString() ?? '',
      dosage: map['dosage']?.toString() ?? '',
      durationDays: FirestoreParsers.parseInt(map['durationDays']),
      quantity: FirestoreParsers.parseInt(map['quantity']),
    );
  }
}

class Prescription {
  final String id;
  final String rxNumber; // e.g. RX-5001
  final String patientName;
  final int patientAge;
  final String patientGender;
  final String doctorId;
  final String doctorName;
  final DateTime date;
  final String instructions;
  final List<PrescriptionMedicineItem> medicines;
  final bool isDispensed;

  const Prescription({
    required this.id,
    required this.rxNumber,
    required this.patientName,
    required this.patientAge,
    required this.patientGender,
    required this.doctorId,
    required this.doctorName,
    required this.date,
    this.instructions = '',
    required this.medicines,
    this.isDispensed = false,
  });

  Prescription copyWith({
    String? id,
    String? rxNumber,
    String? patientName,
    int? patientAge,
    String? patientGender,
    String? doctorId,
    String? doctorName,
    DateTime? date,
    String? instructions,
    List<PrescriptionMedicineItem>? medicines,
    bool? isDispensed,
  }) {
    return Prescription(
      id: id ?? this.id,
      rxNumber: rxNumber ?? this.rxNumber,
      patientName: patientName ?? this.patientName,
      patientAge: patientAge ?? this.patientAge,
      patientGender: patientGender ?? this.patientGender,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      date: date ?? this.date,
      instructions: instructions ?? this.instructions,
      medicines: medicines ?? this.medicines,
      isDispensed: isDispensed ?? this.isDispensed,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'rxNumber': rxNumber,
    'patientName': patientName,
    'patientAge': patientAge,
    'patientGender': patientGender,
    'doctorId': doctorId,
    'doctorName': doctorName,
    'date': FirestoreParsers.toTimestamp(date),
    'instructions': instructions,
    'medicines': medicines.map((e) => e.toMap()).toList(),
    'isDispensed': isDispensed,
  };

  factory Prescription.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawMeds = map['medicines'] as List? ?? const [];
    return Prescription(
      id: id ?? map['id']?.toString() ?? '',
      rxNumber: map['rxNumber']?.toString() ?? '',
      patientName: map['patientName']?.toString() ?? '',
      patientAge: FirestoreParsers.parseInt(map['patientAge']),
      patientGender: map['patientGender']?.toString() ?? '',
      doctorId: map['doctorId']?.toString() ?? '',
      doctorName: map['doctorName']?.toString() ?? '',
      date: FirestoreParsers.parseDate(map['date']),
      instructions: map['instructions']?.toString() ?? '',
      medicines: rawMeds
          .whereType<Map>()
          .map(
            (m) => PrescriptionMedicineItem.fromMap(
              Map<String, dynamic>.from(m),
            ),
          )
          .toList(),
      isDispensed: FirestoreParsers.parseBool(map['isDispensed']),
    );
  }
}

class ControlledDrugEntry {
  final String id;
  final DateTime date;
  final String medicineId;
  final String medicineName;
  final String patientName;
  final String doctorName;
  final String prescriptionNumber;
  final int quantityDispensed; // Smallest units
  final int remainingStockUnits;
  final String pharmacistName;

  const ControlledDrugEntry({
    required this.id,
    required this.date,
    required this.medicineId,
    required this.medicineName,
    required this.patientName,
    required this.doctorName,
    required this.prescriptionNumber,
    required this.quantityDispensed,
    required this.remainingStockUnits,
    required this.pharmacistName,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'date': FirestoreParsers.toTimestamp(date),
    'medicineId': medicineId,
    'medicineName': medicineName,
    'patientName': patientName,
    'doctorName': doctorName,
    'prescriptionNumber': prescriptionNumber,
    'quantityDispensed': quantityDispensed,
    'remainingStockUnits': remainingStockUnits,
    'pharmacistName': pharmacistName,
  };

  factory ControlledDrugEntry.fromMap(Map<String, dynamic> map, {String? id}) {
    return ControlledDrugEntry(
      id: id ?? map['id']?.toString() ?? '',
      date: FirestoreParsers.parseDate(map['date']),
      medicineId: map['medicineId']?.toString() ?? '',
      medicineName: map['medicineName']?.toString() ?? '',
      patientName: map['patientName']?.toString() ?? '',
      doctorName: map['doctorName']?.toString() ?? '',
      prescriptionNumber: map['prescriptionNumber']?.toString() ?? '',
      quantityDispensed: FirestoreParsers.parseInt(map['quantityDispensed']),
      remainingStockUnits: FirestoreParsers.parseInt(
        map['remainingStockUnits'],
      ),
      pharmacistName: map['pharmacistName']?.toString() ?? '',
    );
  }
}
