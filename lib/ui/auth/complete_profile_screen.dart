import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../../state/session.dart';
import '../shared/account_actions.dart';
import '../widgets/app_button.dart';
import 'auth_scaffold.dart';

/// Every customer gives a name and a phone once, because the driver must be
/// able to call them.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: sl<Session>().user?.name);
  late final _phone = TextEditingController(text: localPhone(sl<Session>().user?.phone));

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await sl<AuthRepository>().updateProfile(name: _name.text, phone: normalizePhone(_phone.text));
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      canGoBack: false,
      actions: const [SignOutButton()],
      title: 'خطوة أخيرة',
      subtitle: 'الاسم ورقم الموبايل ليتواصل معك السائق عند التوصيل',
      children: [
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                key: const Key('name'),
                controller: _name,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                decoration: const InputDecoration(
                  labelText: 'الاسم',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: Validators.name,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('phone'),
                controller: _phone,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: const InputDecoration(
                  labelText: 'رقم الموبايل',
                  hintText: '01XXXXXXXXX',
                  prefixIcon: Icon(Icons.phone_rounded),
                ),
                validator: Validators.phone,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AppButton(label: 'ابدأ الطلب', onPressed: _save),
      ],
    );
  }
}
