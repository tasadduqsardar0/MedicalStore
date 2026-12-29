import '../firebase/firestore_collections.dart';

class StoreSettings {
  final String storeName;
  final String address;
  final String phone;
  final String receiptFooter;
  final int nearExpiryDays; // default 30
  final int autoLogoutMinutes; // default 10, 0 = off
  final bool isFirstRunCompleted;

  const StoreSettings({
    this.storeName = 'Tariq Medical Store',
    this.address = 'Main Bazaar, Hujra Shah Muqeem',
    this.phone = '0300-1234567',
    this.receiptFooter = 'Get well soon! Check medicine expiry before leaving.',
    this.nearExpiryDays = 30,
    this.autoLogoutMinutes = 10,
    this.isFirstRunCompleted = false,
  });

  StoreSettings copyWith({
    String? storeName,
    String? address,
    String? phone,
    String? receiptFooter,
    int? nearExpiryDays,
    int? autoLogoutMinutes,
    bool? isFirstRunCompleted,
  }) {
    return StoreSettings(
      storeName: storeName ?? this.storeName,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      receiptFooter: receiptFooter ?? this.receiptFooter,
      nearExpiryDays: nearExpiryDays ?? this.nearExpiryDays,
      autoLogoutMinutes: autoLogoutMinutes ?? this.autoLogoutMinutes,
      isFirstRunCompleted: isFirstRunCompleted ?? this.isFirstRunCompleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'storeName': storeName,
      'address': address,
      'phone': phone,
      'receiptFooter': receiptFooter,
      'nearExpiryDays': nearExpiryDays,
      'autoLogoutMinutes': autoLogoutMinutes,
      'isFirstRunCompleted': isFirstRunCompleted,
    };
  }

  factory StoreSettings.fromMap(Map<String, dynamic> map) {
    return StoreSettings(
      storeName: map['storeName']?.toString() ?? 'Tariq Medical Store',
      address: map['address']?.toString() ?? 'Main Bazaar, Hujra Shah Muqeem',
      phone: map['phone']?.toString() ?? '0300-1234567',
      receiptFooter:
          map['receiptFooter']?.toString() ??
          'Get well soon! Check medicine expiry before leaving.',
      nearExpiryDays: FirestoreParsers.parseInt(
        map['nearExpiryDays'],
        fallback: 30,
      ),
      autoLogoutMinutes: FirestoreParsers.parseInt(
        map['autoLogoutMinutes'],
        fallback: 10,
      ),
      isFirstRunCompleted: FirestoreParsers.parseBool(
        map['isFirstRunCompleted'],
      ),
    );
  }
}
