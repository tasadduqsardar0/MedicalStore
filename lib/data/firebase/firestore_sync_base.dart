import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Shared Cloud Firestore read/write/listener helpers used across repositories.
///
/// Each repository maintains an in-memory cache so existing synchronous getters
/// in Providers and UI screens work with zero latency while syncing changes
/// persistently and in real time with Cloud Firestore.
mixin FirestoreSyncBase {
  FirebaseFirestore get firestore;

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  bool _isConnected = false;
  String? _lastError;

  VoidCallback? onDataChanged;

  bool get isConnected => _isConnected;
  String? get lastError => _lastError;

  @protected
  void markConnected() {
    _isConnected = true;
    _lastError = null;
  }

  @protected
  void markError(Object error) {
    _lastError = error.toString();
    debugPrint('[FirestoreSync] Error: $error');
  }

  @protected
  void notifyChanged() {
    onDataChanged?.call();
  }

  @protected
  Future<List<T>> loadCollection<T>(
    String collection,
    T Function(Map<String, dynamic> map, String id) fromMap,
  ) async {
    try {
      final snap = await firestore.collection(collection).get();
      markConnected();
      return snap.docs.map((doc) => fromMap(doc.data(), doc.id)).toList();
    } catch (e) {
      markError(e);
      return <T>[];
    }
  }

  @protected
  void listenCollection<T>(
    String collection,
    T Function(Map<String, dynamic> map, String id) fromMap,
    void Function(List<T> items) onItems,
  ) {
    final sub = firestore
        .collection(collection)
        .snapshots()
        .listen(
          (snap) {
            markConnected();
            final items = snap.docs
                .map((doc) => fromMap(doc.data(), doc.id))
                .toList();
            onItems(items);
            notifyChanged();
          },
          onError: (Object error) {
            markError(error);
            notifyChanged();
          },
        );
    _subscriptions.add(sub);
  }

  @protected
  Future<bool> writeDoc(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    try {
      await firestore.collection(collection).doc(docId).set(data);
      markConnected();
      return true;
    } catch (e) {
      markError(e);
      return false;
    }
  }

  @protected
  Future<bool> removeDoc(String collection, String docId) async {
    try {
      await firestore.collection(collection).doc(docId).delete();
      markConnected();
      return true;
    } catch (e) {
      markError(e);
      return false;
    }
  }

  @protected
  Future<bool> replaceCollection<T>({
    required String collection,
    required List<T> items,
    required String Function(T item) getId,
    required Map<String, dynamic> Function(T item) toMap,
  }) async {
    try {
      final colRef = firestore.collection(collection);
      final existing = await colRef.get();
      final newIds = items.map(getId).toSet();

      var batch = firestore.batch();
      var ops = 0;

      Future<void> flushIfNeeded({bool force = false}) async {
        if (ops >= 400 || (force && ops > 0)) {
          await batch.commit();
          batch = firestore.batch();
          ops = 0;
        }
      }

      for (final doc in existing.docs) {
        if (!newIds.contains(doc.id)) {
          batch.delete(doc.reference);
          ops++;
          await flushIfNeeded();
        }
      }
      for (final item in items) {
        batch.set(colRef.doc(getId(item)), toMap(item));
        ops++;
        await flushIfNeeded();
      }
      await flushIfNeeded(force: true);
      markConnected();
      return true;
    } catch (e) {
      markError(e);
      return false;
    }
  }

  @protected
  Future<bool> clearCollection(String collection) async {
    try {
      final snap = await firestore.collection(collection).get();
      if (snap.docs.isEmpty) {
        markConnected();
        return true;
      }
      var batch = firestore.batch();
      var ops = 0;
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
        ops++;
        if (ops >= 400) {
          await batch.commit();
          batch = firestore.batch();
          ops = 0;
        }
      }
      if (ops > 0) {
        await batch.commit();
      }
      markConnected();
      return true;
    } catch (e) {
      markError(e);
      return false;
    }
  }

  /// Computes next sequential suffix safely even if earlier records were removed.
  @protected
  int nextSequenceFromCodes(Iterable<String> codes, int baseOffset) {
    var maxSuffix = 0;
    for (final code in codes) {
      final parts = code.split('-');
      if (parts.length < 2) continue;
      final numPart = int.tryParse(parts.last) ?? 0;
      final suffix = numPart - baseOffset;
      if (suffix > maxSuffix) maxSuffix = suffix;
    }
    return maxSuffix + 1;
  }

  Future<void> disposeListeners() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
  }
}
