import 'package:flutter/foundation.dart';

import '../models/app_config.dart';

/// The admin's settings, updated live while somebody is signed in.
class LiveConfig extends ValueNotifier<AppConfig> {
  LiveConfig() : super(const AppConfig());
}
