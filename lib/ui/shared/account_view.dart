import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/di.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../../data/image_repository.dart';
import '../../models/app_user.dart';
import '../../state/session.dart';
import '../router.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/feedback.dart';
import 'account_actions.dart';
import 'change_password_sheet.dart';
import 'support_panel.dart';

/// "My account", the same for every role.
class AccountView extends StatefulWidget {
  const AccountView({super.key});

  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  final _form = GlobalKey<FormState>();
  final _images = sl<ImageRepository>();
  final _auth = sl<AuthRepository>();
  late final _name = TextEditingController(text: sl<Session>().user?.name);
  late final _phone = TextEditingController(text: localPhone(sl<Session>().user?.phone));
  bool _uploading = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await _auth.updateProfile(name: _name.text, phone: normalizePhone(_phone.text));
    if (mounted) showMessage(context, 'تم الحفظ');
  }

  Future<void> _changePhoto(AppUser user) async {
    final XFile? file;
    try {
      file = await _images.pick();
    } catch (_) {
      if (mounted) showMessage(context, 'تعذّر فتح الصور', isError: true);
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    await tryAction(context, () async {
      await _auth.updateProfile(photoUrl: await _images.uploadProfile(user.uid, file!));
      await _images.deleteUrl(user.photoUrl);
    });
    if (mounted) setState(() => _uploading = false);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final user = session.user;
    if (user == null) return const LoadingView();
    final isCustomer = session.role == Role.customer;

    return PageWidth(
      max: 520,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _uploading ? null : () => _changePhoto(user),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AppImage(
                    user.photoUrl,
                    width: 104,
                    height: 104,
                    radius: 52,
                    fallback: Icons.person_rounded,
                  ),
                  if (_uploading) const CircularProgressIndicator(),
                  const PositionedDirectional(
                    bottom: 0,
                    end: 0,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.electricBlue,
                      child: Icon(Icons.camera_alt_rounded, size: 18, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(child: Pill(session.role.label)),
          if (user.email.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(user.email, style: AppTypography.bodySmall, textAlign: TextAlign.center),
            ),
          const SizedBox(height: 20),
          Form(
            key: _form,
            child: Column(
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'الاسم'),
                  validator: Validators.name,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _phone,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'رقم الموبايل'),
                  validator: Validators.phone,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppButton(label: 'حفظ', onPressed: _save),
          const SizedBox(height: 24),
          if (isCustomer) ...[
            _Link(Icons.location_on_outlined, 'عناويني', () => context.push(Routes.addresses)),
            _Link(Icons.favorite_border_rounded, 'متاجري المفضلة', () => context.push(Routes.favorites)),
          ],
          if (_auth.hasPassword)
            _Link(Icons.lock_outline_rounded, 'تغيير كلمة المرور', () => showChangePassword(context)),
          _Link(Icons.privacy_tip_outlined, 'سياسة الخصوصية', () => context.push(Routes.privacy)),
          _Link(Icons.description_outlined, 'شروط الاستخدام', () => context.push(Routes.terms)),
          const SupportPanel(),
          const SizedBox(height: 16),
          AppButton(
            label: 'تسجيل الخروج',
            icon: Icons.logout_rounded,
            kind: ButtonKind.outline,
            onPressed: () async {
              if (await confirm(context, title: 'تسجيل الخروج؟', action: 'خروج')) await signOut();
            },
          ),
          if (isCustomer) ...[
            const SizedBox(height: 16),
            AppButton(
              label: 'حذف الحساب',
              icon: Icons.delete_forever_rounded,
              kind: ButtonKind.danger,
              onPressed: () async {
                final yes = await confirm(
                  context,
                  title: 'حذف الحساب نهائيًا؟',
                  message: 'سيتم حذف بياناتك وعناوينك، ولا يمكن التراجع.',
                  action: 'حذف نهائي',
                  danger: true,
                );
                if (yes) await _auth.deleteAccount();
              },
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                'لإغلاق حساب العمل تواصل مع الإدارة لتسوية الرصيد أولًا.',
                style: AppTypography.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: Icon(icon, color: AppColors.textSecondary),
    title: Text(label, style: AppTypography.titleMedium),
    trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
    onTap: onTap,
  );
}
