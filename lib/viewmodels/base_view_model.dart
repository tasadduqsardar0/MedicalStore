import 'package:flutter/foundation.dart';

/// Lifecycle states exposed by ViewModels to Views in MVVM.
enum ViewState { idle, busy, error, success }

/// Shared base class for all ViewModels (`ChangeNotifier`).
///
/// Manages loading state (`isBusy`), error messaging (`errorMessage`),
/// and safe listener notification when a ViewModel is disposed.
abstract class BaseViewModel extends ChangeNotifier {
  ViewState _state = ViewState.idle;
  String? _errorMessage;
  bool _disposed = false;

  ViewState get state => _state;
  bool get isBusy => _state == ViewState.busy;
  bool get isLoading => isBusy;
  bool get hasError => _state == ViewState.error && _errorMessage != null;
  String? get errorMessage => _errorMessage;

  @protected
  void setIdle() {
    _state = ViewState.idle;
    notifyListenersSafely();
  }

  @protected
  void setBusy() {
    _state = ViewState.busy;
    _errorMessage = null;
    notifyListenersSafely();
  }

  @protected
  void setSuccess() {
    _state = ViewState.success;
    _errorMessage = null;
    notifyListenersSafely();
  }

  @protected
  void setError(String message) {
    _errorMessage = message;
    _state = ViewState.error;
    notifyListenersSafely();
  }

  void clearError() {
    if (_errorMessage == null && _state != ViewState.error) return;
    _errorMessage = null;
    if (_state == ViewState.error) {
      _state = ViewState.idle;
    }
    notifyListenersSafely();
  }

  /// Triggers UI rebuild after background repository/Firestore updates.
  void refresh() => notifyListenersSafely();

  /// Executes an async action while managing busy/error state automatically.
  @protected
  Future<T?> runBusy<T>(
    Future<T> Function() action, {
    String? fallbackErrorMessage,
  }) async {
    setBusy();
    try {
      final result = await action();
      setSuccess();
      return result;
    } catch (e) {
      setError(fallbackErrorMessage ?? e.toString());
      return null;
    }
  }

  @protected
  void notifyListenersSafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
