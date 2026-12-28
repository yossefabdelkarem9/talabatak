import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../core/env.dart';
import '../core/logger.dart';

/// Push notifications. The local emulators cannot send them, so this does
/// nothing in local mode; open screens still update live.
class Push {
  Push(this._db);

  final FirebaseFirestore _db;
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _taps;
  String? _uid;

  /// Call after sign-in with the account, and with null after sign-out.
  Future<void> bind(String? uid, {void Function(String orderId)? onOpenOrder}) async {
    if (AppEnv.isLocal || uid == _uid) return;
    _uid = uid;
    await _refresh?.cancel();
    await _taps?.cancel();
    if (uid == null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      void open(RemoteMessage m) {
        final orderId = m.data['orderId'];
        if (orderId is String) onOpenOrder?.call(orderId);
      }

      _taps = FirebaseMessaging.onMessageOpenedApp.listen(open);
      final launched = await messaging.getInitialMessage();
      if (launched != null) open(launched);
      final token = await messaging.getToken();
      if (token != null) await _save(uid, token);
      _refresh = messaging.onTokenRefresh.listen((t) => _save(uid, t));
    } catch (e, s) {
      Log.error('Push setup failed', e, s);
    }
  }

  /// Must run before signing out: afterwards the account can't be written.
  Future<void> forget() async {
    final uid = _uid;
    if (AppEnv.isLocal || uid == null) return;
    try {
      await _db.doc('users/$uid').update({'fcmToken': FieldValue.delete()});
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      Log.info('Push token not removed: $e');
    }
  }

  Future<void> _save(String uid, String token) =>
      _db.doc('users/$uid').update({'fcmToken': token, 'updatedAt': FieldValue.serverTimestamp()});
}
