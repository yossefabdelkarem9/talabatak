import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/errors.dart';
import '../models/app_user.dart';
import '../models/parse.dart';
import 'backend.dart';

/// Sign-in and the signed-in person's own profile.
class AuthRepository {
  AuthRepository(this._auth, this._db, this._backend);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final Backend _backend;

  DocumentReference<Json> _user(String uid) => _db.doc('users/$uid');

  User? get current => _auth.currentUser;
  Stream<User?> changes() => _auth.authStateChanges();

  /// The role is read from the signed token, never from an editable document.
  /// Refreshes the token so a role given a minute ago works at once; offline,
  /// the last known token is used.
  Future<Role> role() async {
    final user = _auth.currentUser;
    if (user == null) return Role.customer;
    try {
      final token = await user.getIdTokenResult(true).timeout(const Duration(seconds: 8));
      return Role.parse(token.claims?['role']);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'network-request-failed') rethrow;
    } on TimeoutException {
      // Offline: fall through to the cached token.
    }
    return Role.parse((await user.getIdTokenResult()).claims?['role']);
  }

  Stream<AppUser?> watchProfile(String uid) => _user(uid).watch(AppUser.fromMap);

  /// Creates the profile document on the first sign-in.
  Future<void> createProfile() => guard(() async {
    final user = _auth.currentUser!;
    final ref = _user(user.uid);
    if ((await ref.get()).exists) return;
    await ref.set({
      'uid': user.uid,
      'name': user.displayName ?? '',
      'phone': user.phoneNumber ?? '',
      'email': user.email ?? '',
      'photoUrl': '',
      'role': Role.customer.name,
      'isActive': true,
      'isBlocked': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  });

  Future<void> updateProfile({String? name, String? phone, String? photoUrl}) => guard(
    () => _user(_auth.currentUser!.uid).update({
      'name': ?name?.trim(),
      'phone': ?phone,
      'photoUrl': ?photoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  Future<void> setFavorite(String storeId, bool on) => guard(
    () => _user(_auth.currentUser!.uid).update({
      'favorites': on ? FieldValue.arrayUnion([storeId]) : FieldValue.arrayRemove([storeId]),
    }),
  );

  /// Accounts made by phone number have no password.
  bool get hasPassword =>
      _auth.currentUser?.providerData.any((p) => p.providerId == EmailAuthProvider.PROVIDER_ID) ?? false;

  Future<void> changePassword(String current, String next) => guard(() async {
    final user = _auth.currentUser!;
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: current),
    );
    await user.updatePassword(next);
  });

  Future<void> signIn(String email, String password) =>
      guard(() => _auth.signInWithEmailAndPassword(email: email.trim(), password: password));

  Future<void> register(String email, String password) => guard(() async {
    await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
  });

  Future<void> sendEmailVerification() => guard(() => _auth.currentUser!.sendEmailVerification());

  /// Asks the server whether the email link was opened.
  Future<bool> reloadEmailVerified() => guard(() async {
    await _auth.currentUser?.reload();
    return _auth.currentUser?.emailVerified ?? false;
  });

  Future<void> sendPasswordReset(String email) => guard(() async {
    await _auth.setLanguageCode('ar');
    await _auth.sendPasswordResetEmail(email: email.trim());
  });

  /// Sends an SMS code and returns the id to confirm it with. Returns null
  /// when Android read the SMS by itself and the person is already signed in.
  Future<String?> sendSmsCode(String phone) {
    final result = Completer<String?>();
    void fail(Object e, [StackTrace? s]) {
      if (!result.isCompleted) result.completeError(toAppException(e, s));
    }

    _auth
        .verifyPhoneNumber(
          phoneNumber: phone,
          verificationCompleted: (credential) async {
            try {
              await _auth.signInWithCredential(credential);
              if (!result.isCompleted) result.complete(null);
            } catch (e, s) {
              fail(e, s);
            }
          },
          verificationFailed: fail,
          codeSent: (id, _) {
            if (!result.isCompleted) result.complete(id);
          },
          codeAutoRetrievalTimeout: (_) {},
        )
        .catchError(fail);
    return result.future;
  }

  Future<void> confirmSmsCode(String verificationId, String code) => guard(
    () => _auth.signInWithCredential(
      PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code),
    ),
  );

  Future<void> signOut() => guard(_auth.signOut);

  /// The server removes the personal data, then the sign-in itself.
  Future<void> deleteAccount() async {
    await _backend.call('deleteMyAccount');
    await signOut();
  }
}
