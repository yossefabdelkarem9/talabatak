import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'env.dart';

/// Where the local test server (Firebase emulators) lives. Only used while
/// [AppEnv.isLocal]; the live build never touches this file.
abstract final class LocalServer {
  static const authPort = 9099;
  static const firestorePort = 8080;
  static const databasePort = 9000;
  static const storagePort = 9199;
  static const functionsPort = 5001;

  static const _key = 'local_server_host';
  static String host = 'localhost';

  /// Finds a server that answers, or returns false so the app can ask for its
  /// address. On the web it is simply the machine that served the page.
  static Future<bool> find(SharedPreferences prefs) async {
    if (kIsWeb) {
      host = AppEnv.localHost.isNotEmpty ? AppEnv.localHost : Uri.base.host;
      return true;
    }
    final candidates = {
      if (AppEnv.localHost.isNotEmpty) AppEnv.localHost,
      ?prefs.getString(_key),
      if (Platform.isAndroid) '10.0.2.2' else 'localhost', // this computer, from an emulator
    };
    for (final candidate in candidates) {
      if (await use(prefs, candidate, timeout: const Duration(seconds: 2))) return true;
    }
    return false;
  }

  /// Switches to [address] when a server really answers there.
  static Future<bool> use(
    SharedPreferences prefs,
    String address, {
    Duration timeout = const Duration(seconds: 6), // typed by hand: be patient on weak Wi-Fi
  }) async {
    if (!await _answers(address, timeout)) return false;
    host = address;
    await prefs.setString(_key, address);
    return true;
  }

  /// Looks for the server on the same Wi-Fi network.
  static Future<String?> scan() async {
    final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    for (final address in interfaces.expand((i) => i.addresses)) {
      final prefix = address.address.substring(0, address.address.lastIndexOf('.') + 1);
      final found = Completer<String?>();
      final checks = [
        for (var i = 1; i < 255; i++)
          _answers('$prefix$i', const Duration(milliseconds: 1500)).then((ok) {
            if (ok && !found.isCompleted) found.complete('$prefix$i');
          }),
      ];
      unawaited(
        Future.wait(checks).then((_) {
          if (!found.isCompleted) found.complete(null);
        }),
      );
      final result = await found.future;
      if (result != null) return result;
    }
    return null;
  }

  static Future<bool> _answers(String address, Duration timeout) async {
    try {
      final socket = await Socket.connect(address, firestorePort, timeout: timeout);
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }
}
