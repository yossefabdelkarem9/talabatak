import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/di.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../router.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';

/// Shown once, the first time the app is opened.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _slides = [
    (
      Icons.storefront_rounded,
      'كل محلاتك في طلب واحد',
      'اطلب من أكثر من مطعم ومحل في نفس الطلب، بتوصيلة واحدة',
    ),
    (
      Icons.location_on_rounded,
      'تابع طلبك لحظة بلحظة',
      'شوف حالة كل متجر، ومكان السائق على الخريطة وهو في الطريق',
    ),
    (Icons.payments_rounded, 'ادفع عند الاستلام', 'راجع طلبك وادفع نقدًا للسائق عند الباب'),
  ];

  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await sl<SharedPreferences>().setBool(onboardingDoneKey, true);
    if (mounted) context.go(Routes.login);
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: PageWidth(
          max: 480,
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: _finish, child: const Text('تخطّي')),
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [
                    for (final (icon, title, text) in _slides)
                      Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            children: [
                              Container(
                                width: 150,
                                height: 150,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: AppColors.primaryGradient,
                                ),
                                child: Icon(icon, size: 72, color: Colors.white),
                              ),
                              const SizedBox(height: 40),
                              Text(title, style: AppTypography.displaySmall, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              Text(
                                text,
                                style: AppTypography.bodyLarge.copyWith(color: AppColors.textSecondary),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.all(4),
                      width: i == _index ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _index ? AppColors.electricBlue : AppColors.borderLight,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: AppButton(
                  label: last ? 'ابدأ الآن' : 'التالي',
                  onPressed: last
                      ? _finish
                      : () => _pages.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
