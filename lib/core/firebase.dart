import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';
import 'di.dart';
import 'env.dart';
import 'local_server.dart';
import 'logger.dart';

/// Connects to the local emulators or to the live project, then registers
/// every service.
Future<void> startFirebase(SharedPreferences prefs) async {
  await Firebase.initializeApp(options: _options());

  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  final functions = FirebaseFunctions.instanceFor(region: AppEnv.functionsRegion);
  final storage = FirebaseStorage.instance;
  final realtime = FirebaseDatabase.instance;

  if (AppEnv.isLocal) {
    final host = LocalServer.host;
    db.settings = const Settings(persistenceEnabled: false);
    db.useFirestoreEmulator(host, LocalServer.firestorePort);
    functions.useFunctionsEmulator(host, LocalServer.functionsPort);
    realtime.useDatabaseEmulator(host, LocalServer.databasePort);
    await storage.useStorageEmulator(host, LocalServer.storagePort);
    await auth.useAuthEmulator(host, LocalServer.authPort);
  } else {
    db.settings = const Settings(persistenceEnabled: true);
    if (!kIsWeb) _reportCrashes();
  }

  registerServices(
    prefs: prefs,
    auth: auth,
    db: db,
    functions: functions,
    realtime: realtime,
    storage: storage,
  );
}

FirebaseOptions _options() {
  final live = DefaultFirebaseOptions.currentPlatform;
  if (!AppEnv.isLocal) {
    return AppEnv.liveDatabaseUrl.isEmpty ? live : live.copyWith(databaseURL: AppEnv.liveDatabaseUrl);
  }
  // A "demo-" project: nothing here can reach the live one.
  return live.copyWith(
    apiKey: 'AIzaSy000000000000000000000000000000000', // right shape, belongs to nobody
    projectId: AppEnv.localProjectId,
    authDomain: '${AppEnv.localProjectId}.firebaseapp.com',
    storageBucket: '${AppEnv.localProjectId}.appspot.com',
    databaseURL: 'https://${AppEnv.localProjectId}-default-rtdb.firebaseio.com',
  );
}

void _reportCrashes() {
  final crashlytics = FirebaseCrashlytics.instance;
  crashlytics.setCrashlyticsCollectionEnabled(kReleaseMode);
  FlutterError.onError = crashlytics.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    crashlytics.recordError(error, stack, fatal: true);
    return true;
  };
  Log.onError = (error, stack, message) => crashlytics.recordError(error, stack, reason: message);
}
