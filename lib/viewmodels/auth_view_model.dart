import 'dart:async';

import 'package:flutter/material.dart';

import '../data/models/user_model.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/staff_repository.dart';
import 'base_view_model.dart';

/// ViewModel managing authentication, owner onboarding, recovery codes,
/// role switching, and inactivity auto-logout.
class AuthViewModel extends BaseViewModel {
  final StaffRepository _staffRepository;
  final SettingsRepository _settingsRepository;

  User? _currentUser;
  UserRole? _previewRole;
  String _latestRecoveryCode = '';
  Timer? _inactivityTimer;

  AuthViewModel({
    required StaffRepository staffRepository,
    required SettingsRepository settingsRepository,
  }) : _staffRepository = staffRepository,
       _settingsRepository = settingsRepository;

  User? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isRealOwner => _currentUser?.role == UserRole.owner;
  UserRole? get effectiveRole => _previewRole ?? _currentUser?.role;
  bool get isOwner => effectiveRole == UserRole.owner;
  bool get isStaff => effectiveRole == UserRole.staff;
  String get latestRecoveryCode => _latestRecoveryCode;
  bool get isFirstRunCompleted =>
      _settingsRepository.getSettings().isFirstRunCompleted;

  bool hasRole(UserRole role) {
    final activeRole = effectiveRole;
    if (activeRole == null) return false;
    if (activeRole == UserRole.owner) return true;
    return activeRole == role;
  }

  /// Initial setup for owner on first run (manages busy/error state in VM).
  Future<String> setupOwner({
    required String name,
    required String username,
    required String password,
    required String phone,
  }) async {
    setBusy();
    final recoveryCode = _settingsRepository.generateRecoveryCode();
    final owner = User(
      id: 'owner-1',
      name: name.trim(),
      username: username.trim().toLowerCase(),
      password: password,
      role: UserRole.owner,
      phone: phone.trim(),
      isActive: true,
      recoveryCode: recoveryCode,
    );

    _staffRepository.addUser(owner);
    _currentUser = owner;
    _latestRecoveryCode = recoveryCode;

    final currentSettings = _settingsRepository.getSettings();
    _settingsRepository.updateSettings(
      currentSettings.copyWith(
        isFirstRunCompleted: true,
        phone: phone.trim().isNotEmpty ? phone.trim() : currentSettings.phone,
      ),
    );

    _resetInactivityTimer();
    setSuccess();
    return recoveryCode;
  }

  /// Authenticate with username and password (populates [errorMessage] on failure).
  bool login(String username, String password) {
    setBusy();
    final cleanUsername = username.trim().toLowerCase();
    final user = _staffRepository.getUserByUsername(cleanUsername);

    if (user != null && user.password == password && user.isActive) {
      _currentUser = user;
      _previewRole = null;
      _resetInactivityTimer();
      setSuccess();
      return true;
    }

    setError('Invalid username or password. Please try again.');
    return false;
  }

  /// Update password for logged-in user.
  bool changePassword(String currentPassword, String newPassword) {
    if (_currentUser == null || _currentUser!.password != currentPassword) {
      setError('Current password is incorrect.');
      return false;
    }
    final updated = _currentUser!.copyWith(password: newPassword);
    _staffRepository.updateUser(updated);
    _currentUser = updated;
    setSuccess();
    return true;
  }

  /// Reset password using recovery code; generates a brand-new recovery code.
  String? resetPasswordWithRecoveryCode({
    required String username,
    required String recoveryCode,
    required String newPassword,
  }) {
    setBusy();
    final cleanUsername = username.trim().toLowerCase();
    final user = _staffRepository.getUserByUsername(cleanUsername);

    if (user != null &&
        user.isOwner &&
        user.recoveryCode.toUpperCase().replaceAll('-', '') ==
            recoveryCode.trim().toUpperCase().replaceAll('-', '')) {
      final newCode = _settingsRepository.generateRecoveryCode();
      final updatedUser = user.copyWith(
        password: newPassword,
        recoveryCode: newCode,
      );
      _staffRepository.updateUser(updatedUser);
      _latestRecoveryCode = newCode;
      setSuccess();
      return newCode;
    }

    setError(
      'Invalid username or recovery code. Please check and try again.',
    );
    return null;
  }

  /// Change effective role dynamically (Developer Tools for testing).
  void switchRole(UserRole newRole) {
    if (isRealOwner) {
      _previewRole = newRole;
      notifyListenersSafely();
    }
  }

  VoidCallback? onAutoLogout;

  /// Reset user inactivity timer.
  void userActivityDetected() {
    _resetInactivityTimer();
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    final minutes = _settingsRepository.getSettings().autoLogoutMinutes;
    if (minutes > 0 && _currentUser != null) {
      _inactivityTimer = Timer(Duration(minutes: minutes), () {
        logout();
        onAutoLogout?.call();
      });
    }
  }

  void logout() {
    _currentUser = null;
    _previewRole = null;
    _inactivityTimer?.cancel();
    clearError();
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    super.dispose();
  }
}
