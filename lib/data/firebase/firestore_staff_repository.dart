import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/audit_model.dart';
import '../models/user_model.dart';
import '../repositories/demo_data.dart';
import '../repositories/staff_repository.dart';
import 'firestore_collections.dart';
import 'firestore_sync_base.dart';

class FirestoreStaffRepository
    with FirestoreSyncBase
    implements StaffRepository {
  @override
  final FirebaseFirestore firestore;

  final List<User> _users = [];
  final List<ActivityLog> _logs = [];

  FirestoreStaffRepository({FirebaseFirestore? firestore})
    : firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> init() async {
    final results = await Future.wait([
      loadCollection(
        FirestoreCollections.users,
        (map, id) => User.fromMap(map, id: id),
      ),
      loadCollection(
        FirestoreCollections.activityLogs,
        (map, id) => ActivityLog.fromMap(map, id: id),
      ),
    ]);

    _applyUsers(results[0] as List<User>);
    _applyLogs(results[1] as List<ActivityLog>);

    listenCollection(
      FirestoreCollections.users,
      (map, id) => User.fromMap(map, id: id),
      _applyUsers,
    );
    listenCollection(
      FirestoreCollections.activityLogs,
      (map, id) => ActivityLog.fromMap(map, id: id),
      _applyLogs,
    );
  }

  void _applyUsers(List<User> items) {
    items.sort((a, b) => a.name.compareTo(b.name));
    _users
      ..clear()
      ..addAll(items);
  }

  void _applyLogs(List<ActivityLog> items) {
    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _logs
      ..clear()
      ..addAll(items);
  }

  @override
  List<User> getStaffList() => List.unmodifiable(_users);

  @override
  User? getUserById(String id) {
    for (final u in _users) {
      if (u.id == id) return u;
    }
    return null;
  }

  @override
  User? getUserByUsername(String username) {
    final clean = username.trim().toLowerCase();
    for (final u in _users) {
      if (u.username.toLowerCase() == clean) return u;
    }
    return null;
  }

  @override
  void addUser(User user) {
    _users.add(user);
    unawaited(writeDoc(FirestoreCollections.users, user.id, user.toMap()));
  }

  @override
  void updateUser(User user) {
    final idx = _users.indexWhere((u) => u.id == user.id);
    if (idx != -1) _users[idx] = user;
    unawaited(writeDoc(FirestoreCollections.users, user.id, user.toMap()));
  }

  @override
  void deleteUser(String id) {
    _users.removeWhere((u) => u.id == id);
    unawaited(removeDoc(FirestoreCollections.users, id));
  }

  @override
  List<ActivityLog> getActivityLogs() => List.unmodifiable(_logs);

  @override
  void logActivity(ActivityLog log) {
    _logs.insert(0, log);
    unawaited(
      writeDoc(FirestoreCollections.activityLogs, log.id, log.toMap()),
    );
  }

  @override
  void loadDemoData() {
    unawaited(loadDemoDataAsync());
  }

  Future<void> loadDemoDataAsync() async {
    final demoLogs = DemoData.activityLogs;
    _applyLogs(List.of(demoLogs));

    final addedStaff = <User>[];
    if (!_users.any((u) => u.username == 'ali')) {
      const ali = User(
        id: 'staff-2',
        name: 'Ali Raza',
        username: 'ali',
        password: '123',
        role: UserRole.staff,
        phone: '0304-9876543',
        isActive: true,
      );
      _users.add(ali);
      addedStaff.add(ali);
    }
    if (!_users.any((u) => u.username == 'usman')) {
      const usman = User(
        id: 'staff-3',
        name: 'Usman Ghani',
        username: 'usman',
        password: '123',
        role: UserRole.staff,
        phone: '0308-1122334',
        isActive: true,
      );
      _users.add(usman);
      addedStaff.add(usman);
    }

    await Future.wait([
      replaceCollection<ActivityLog>(
        collection: FirestoreCollections.activityLogs,
        items: demoLogs,
        getId: (l) => l.id,
        toMap: (l) => l.toMap(),
      ),
      for (final user in addedStaff)
        writeDoc(FirestoreCollections.users, user.id, user.toMap()),
    ]);
  }

  @override
  void clearData() {
    unawaited(clearDataAsync());
  }

  Future<void> clearDataAsync() async {
    final ownersOnly = _users.where((u) => u.role == UserRole.owner).toList();
    _users
      ..clear()
      ..addAll(ownersOnly);
    _logs.clear();

    await Future.wait([
      replaceCollection<User>(
        collection: FirestoreCollections.users,
        items: ownersOnly,
        getId: (u) => u.id,
        toMap: (u) => u.toMap(),
      ),
      clearCollection(FirestoreCollections.activityLogs),
    ]);
  }
}
