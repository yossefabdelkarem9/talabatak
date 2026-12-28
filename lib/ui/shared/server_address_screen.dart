import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors.dart';
import '../../core/local_server.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';

/// Local builds only: tells the phone which computer runs the test server.
class ServerAddressScreen extends StatefulWidget {
  const ServerAddressScreen({super.key, required this.prefs, required this.onConnected});

  final SharedPreferences prefs;
  final Future<void> Function() onConnected;

  @override
  State<ServerAddressScreen> createState() => _ServerAddressScreenState();
}

class _ServerAddressScreenState extends State<ServerAddressScreen> {
  final _host = TextEditingController();

  @override
  void dispose() {
    _host.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final address = westernDigits(_host.text).trim();
    if (address.isEmpty) throw const AppException('اكتب عنوان الكمبيوتر أولًا.');
    if (!await LocalServer.use(widget.prefs, address)) {
      throw const AppException(
        'لا يوجد سيرفر على هذا العنوان. تأكد أنه يعمل وأن الموبايل على نفس الواي فاي.',
      );
    }
    await widget.onConnected();
  }

  Future<void> _scan() async {
    final found = await LocalServer.scan();
    if (found == null) {
      throw const AppException('لم نجد السيرفر على هذه الشبكة. شغّله على الكمبيوتر أو اكتب العنوان بيدك.');
    }
    _host.text = found;
    await _connect();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: PageWidth(
          max: 440,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 32),
              const Center(child: TalabatkLogo(fontSize: 40)),
              const SizedBox(height: 32),
              const Text('نسخة التجربة المحلية', style: AppTypography.headlineLarge),
              const SizedBox(height: 8),
              Text(
                'شغّل السيرفر المحلي على الكمبيوتر، ووصّل الموبايل بنفس شبكة الواي فاي، ثم اضغط «بحث تلقائي».',
                style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              AppButton(label: 'بحث تلقائي', icon: Icons.wifi_find_rounded, onPressed: _scan),
              const SizedBox(height: 32),
              const Text('أو اكتب عنوان الكمبيوتر', style: AppTypography.titleMedium),
              const SizedBox(height: 8),
              TextField(
                controller: _host,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  hintText: '192.168.1.10',
                  hintTextDirection: TextDirection.ltr,
                ),
              ),
              const SizedBox(height: 12),
              AppButton(label: 'اتصال', kind: ButtonKind.outline, onPressed: _connect),
            ],
          ),
        ),
      ),
    );
  }
}
