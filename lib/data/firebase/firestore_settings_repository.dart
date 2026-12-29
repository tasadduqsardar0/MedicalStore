import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/settings_model.dart';
import '../repositories/settings_repository.dart';
import 'firestore_collections.dart';
import 'firestore_sync_base.dart';

class FirestoreSettingsRepository
    with FirestoreSyncBase
    implements SettingsRepository {
  @override
  final FirebaseFirestore firestore;

  StoreSettings _settings = const StoreSettings(isFirstRunCompleted: false);
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _settingsSub;

  FirestoreSettingsRepository({FirebaseFirestore? firestore})
    : firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> init() async {
    final docRef = firestore
        .collection(FirestoreCollections.storeSettings)
        .doc(FirestoreCollections.storeSettingsDocId);
    try {
      final snap = await docRef.get();
      markConnected();
      final data = snap.data();
      if (snap.exists && data != null) {
        _settings = StoreSettings.fromMap(data);
      } else {
        await docRef.set(_settings.toMap());
      }
    } catch (e) {
      markError(e);
    }

    _settingsSub = docRef.snapshots().listen(
      (snap) {
        markConnected();
        final data = snap.data();
        if (snap.exists && data != null) {
          _settings = StoreSettings.fromMap(data);
          notifyChanged();
        }
      },
      onError: (Object error) {
        markError(error);
        notifyChanged();
      },
    );
  }

  @override
  StoreSettings getSettings() => _settings;

  @override
  void updateSettings(StoreSettings settings) {
    _settings = settings;
    unawaited(
      writeDoc(
        FirestoreCollections.storeSettings,
        FirestoreCollections.storeSettingsDocId,
        settings.toMap(),
      ),
    );
  }

  Future<bool> ensurePersisted() {
    return writeDoc(
      FirestoreCollections.storeSettings,
      FirestoreCollections.storeSettingsDocId,
      _settings.toMap(),
    );
  }

  @override
  String generateRecoveryCode() {
    final random = Random();
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    String segment() =>
        List.generate(4, (_) => chars[random.nextInt(chars.length)]).join();
    return '${segment()}-${segment()}-${segment()}';
  }

  @override
  Future<void> disposeListeners() async {
    await _settingsSub?.cancel();
    _settingsSub = null;
    await super.disposeListeners();
  }
}
