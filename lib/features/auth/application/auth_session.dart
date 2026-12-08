import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';
import '../domain/user_profile.dart';

enum AuthStatus {
  /// Waiting for the stored session to be restored.
  initializing,
  signedOut,
  loadingProfile,

  /// Signed in with a profile and a recognised role.
  ready,

  /// Signed in, but the profile is missing, unreadable or has an
  /// unrecognised role.
  profileError,
}

/// App-wide authentication state, used by the router to pick screens.
class AuthSession extends ChangeNotifier {
  AuthSession(this._repository);

  final AuthRepository _repository;

  StreamSubscription<Object?>? _subscription;
  AuthStatus _status = AuthStatus.initializing;
  UserProfile? _profile;
  String? _userId;
  String? _errorMessage;
  int _loadGeneration = 0;
  bool _disposed = false;

  AuthStatus get status => _status;
  UserProfile? get profile => _profile;
  String? get errorMessage => _errorMessage;
  AuthRepository get repository => _repository;

  void start() {
    _subscription ??= _repository.authStateChanges.listen(
      (state) => _onUserChanged(state.session?.user.id),
      onError: (Object _) => _onUserChanged(null),
    );
    _onUserChanged(_repository.currentUser?.id);
  }

  /// Reloads the profile, for example after an administrator approves a
  /// staff account. With [showLoading] false, the current screen stays
  /// visible while the request runs.
  Future<void> refreshProfile({bool showLoading = true}) async {
    if (_userId == null) return;
    await _loadProfile(showLoading: showLoading);
  }

  Future<void> signOut() async {
    try {
      await _repository.signOut();
    } finally {
      _onUserChanged(null);
    }
  }

  void _onUserChanged(String? userId) {
    if (userId == null) {
      _loadGeneration++;
      final changed = _status != AuthStatus.signedOut;
      _userId = null;
      _profile = null;
      _errorMessage = null;
      _status = AuthStatus.signedOut;
      if (changed) _notify();
      return;
    }

    // Token refreshes repeat the same user. Only reload when the user
    // changes or the previous load failed.
    if (userId == _userId && _status != AuthStatus.profileError) return;

    _userId = userId;
    _loadProfile(showLoading: true);
  }

  Future<void> _loadProfile({required bool showLoading}) async {
    final generation = ++_loadGeneration;
    final userId = _userId!;

    if (showLoading) {
      _status = AuthStatus.loadingProfile;
      _errorMessage = null;
      _notify();
    }

    try {
      final profile = await _repository.fetchProfile(userId);
      if (generation != _loadGeneration) return;

      if (profile == null) {
        _setError('No profile was found for this account.');
      } else if (profile.role == UserRole.unknown) {
        _setError('This account has an unrecognised role. '
            'Contact the IT Support Office.');
      } else {
        _profile = profile;
        _errorMessage = null;
        _status = AuthStatus.ready;
      }
    } catch (_) {
      if (generation != _loadGeneration) return;
      _setError('Your profile could not be loaded. '
          'Check your connection and try again.');
    }

    _notify();
  }

  void _setError(String message) {
    _profile = null;
    _errorMessage = message;
    _status = AuthStatus.profileError;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
