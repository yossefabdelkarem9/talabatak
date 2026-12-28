import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/env.dart';
import 'core/firebase.dart';
import 'core/local_server.dart';
import 'core/theme/app_theme.dart';
import 'ui/app.dart';
import 'ui/shared/server_address_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  final prefs = await SharedPreferences.getInstance();

  // The local build first has to find the test server on the network.
  if (AppEnv.isLocal && !await LocalServer.find(prefs)) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: ServerAddressScreen(prefs: prefs, onConnected: () => _start(prefs)),
      ),
    );
    return;
  }
  await _start(prefs);
}

Future<void> _start(SharedPreferences prefs) async {
  await startFirebase(prefs);
  runApp(const TalabatakApp());
}
