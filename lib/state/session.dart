import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/errors.dart';
import '../data/auth_repository.dart';
import '../models/app_user.dart';

enum SessionStatus {
  /// Finding out who is signed in.
  loading,
  signedOut,
  verifyEmail,
  completeProfile,
  blocked,
  ready,

  /// Signed in, but the account could not be loaded (usually offline).
  failed,
}

/// Who is using the app and what they may open. The router follows this.
class Session extends ChangeNotifier {
  Session(this._repo, {required this.requireVerifiedEmail}) {
    _authSub = _repo.changes().listen(_onAuth);
  }

  final AuthRepository _repo;
  final bool requireVerifiedEmail;

  late final StreamSubscription<User?> _authSub;
  StreamSubscription<AppUser?>? _profileSub;

  SessionStatus _status = SessionStatus.loading;
  AppUser? _user;
  Role _role = Role.customer;
  String? _error;

  SessionStatus get status => _status;
  AppUser? get user => _user;
  String? get uid => _user?.uid;
  Role get role => _role;
  String? get error => _error;
  bool get isReady => _status == SessionStatus.ready;

  void _set(SessionStatus status, {String? error}) {
    _status = status;
    _error = error;
    notifyListeners();
  }

  Future<void> _onAuth(User? authUser) async {
    await _profileSub?.cancel();
    _profileSub = null;
    if (authUser == null) {
      _user = null;
      _role = Role.customer;
      return _set(SessionStatus.signedOut);
    }
    try {
      _role = await _repo.role();
    } catch (e) {
      return _roleFailed(e);
    }
    if (_repo.current?.uid != authUser.uid) return; // signed out meanwhile
    _profileSub = _repo
        .watchProfile(authUser.uid)
        .listen(
          _onProfile,
          onError: (Object e, StackTrace s) =>
              _set(SessionStatus.failed, error: toAppException(e, s).message),
        );
  }

  void _roleFailed(Object e) {
    final failure = toAppException(e);
    const locked = {'user-disabled', 'user-token-expired', 'user-token-revoked'};
    _set(
      locked.contains(failure.code) ? SessionStatus.blocked : SessionStatus.failed,
      error: failure.message,
    );
  }

  Future<void> _onProfile(AppUser? profile) async {
    if (profile == null) {
      try {
        await _repo.createProfile(); // its snapshot comes back here
      } catch (e, s) {
        _set(SessionStatus.failed, error: toAppException(e, s).message);
      }
      return;
    }
    // Promoted to driver, store or admin while signed in: get the new powers.
    if (profile.role != _role && !profile.isBlocked) {
      try {
        _role = await _repo.role();
      } catch (e) {
        return _roleFailed(e);
      }
    }
    _user = profile;
    _set(_statusOf(profile));
  }

  SessionStatus _statusOf(AppUser u) {
    if (u.isBlocked) return SessionStatus.blocked;
    if (_role != Role.customer) return SessionStatus.ready;
    final account = _repo.current;
    if (requireVerifiedEmail && (account?.email ?? '').isNotEmpty && !account!.emailVerified) {
      return SessionStatus.verifyEmail;
    }
    return u.isComplete ? SessionStatus.ready : SessionStatus.completeProfile;
  }

  Future<void> retry() async {
    _set(SessionStatus.loading);
    await _onAuth(_repo.current);
  }

  /// After opening the link in the verification email.
  Future<bool> checkEmailVerified() async {
    final verified = await _repo.reloadEmailVerified();
    if (verified && _user != null) _set(_statusOf(_user!));
    return verified;
  }

  @override
  void dispose() {
    _authSub.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
