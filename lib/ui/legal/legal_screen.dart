import 'package:flutter/material.dart';

import '../../core/theme/app_typography.dart';
import '../widgets/common.dart';

/// Draft texts. A lawyer must review them before release, and the privacy
/// policy must also be published on a public web page for the app stores.
class LegalScreen extends StatelessWidget {
  const LegalScreen.privacy({super.key}) : _title = 'سياسة الخصوصية', _sections = _privacy;

  const LegalScreen.terms({super.key}) : _title = 'شروط الاستخدام', _sections = _terms;

  final String _title;
  final List<(String, String)> _sections;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_title)),
    body: PageWidth(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final (heading, text) in _sections) ...[
            Text(heading, style: AppTypography.titleLarge),
            const SizedBox(height: 6),
            Text(text, style: AppTypography.bodyMedium),
            const SizedBox(height: 20),
          ],
        ],
      ),
    ),
  );
}

const _privacy = [
  (
    'ما البيانات التي نجمعها',
    'الاسم ورقم الموبايل والبريد الإلكتروني، وعناوين التوصيل التي تضيفها، وطلباتك وتقييماتك، '
        'وصورتك الشخصية إذا أضفتها، ورمز الجهاز اللازم لإرسال الإشعارات، وتقارير الأعطال التقنية.',
  ),
  (
    'لماذا نستخدمها',
    'لتنفيذ طلباتك وتوصيلها، والتواصل معك بشأنها، وحساب مستحقات المتاجر والسائقين، ومنع إساءة الاستخدام، وإصلاح الأعطال.',
  ),
  (
    'من يراها',
    'المتجر يرى اسمك وأصناف طلبك فقط، ولا يرى رقمك أو عنوانك. السائق الذي استلم طلبك يرى اسمك ورقمك وعنوانك حتى يوصّل الطلب. '
        'تعليقك في التقييم يراه المتجر والإدارة فقط. لا نبيع بياناتك.',
  ),
  (
    'الموقع الجغرافي',
    'نستخدم موقع العميل فقط عندما يضغط «موقعي الحالي» لتحديد العنوان. '
        'موقع السائق يُشارك مع العميل بعد استلام الطلب من المتجر وحتى التسليم، حتى لو كان التطبيق في الخلفية، '
        'ونحتفظ بآخر موقع فقط ثم نحذفه عند انتهاء الطلب.',
  ),
  (
    'أين تُحفظ',
    'تُحفظ البيانات على خدمات Google Firebase. وتُحمَّل صور الخرائط من مزوّد خرائط خارجي يصله عنوان الإنترنت الخاص بجهازك.',
  ),
  (
    'حقوقك وحذف الحساب',
    'يمكنك تعديل بياناتك من «حسابي». ويمكنك حذف حسابك نهائيًا من نفس الصفحة، فتُحذف بياناتك وعناوينك وصورتك فورًا. '
        'تبقى سجلات الطلبات المكتملة بدون اسمك ورقمك وعنوانك لأغراض الحسابات.',
  ),
];

const _terms = [
  ('دور التطبيق', 'التطبيق يربط العميل بالمتاجر والسائقين. المتجر مسؤول عن أصنافه وأسعاره وجودتها.'),
  (
    'الأسعار والتوصيل',
    'ترى إجمالي الطلب ورسوم التوصيل قبل التأكيد. تزيد الرسوم عند الطلب من أكثر من متجرين. '
        'إذا رفض متجر جزءًا من الطلب تُخصم أصنافه من الإجمالي.',
  ),
  ('الدفع', 'الدفع نقدًا للسائق عند الاستلام.'),
  ('الإلغاء', 'يمكنك إلغاء الطلب مجانًا قبل أن يبدأ أي متجر في تجهيزه. بعد ذلك تواصل مع خدمة العملاء.'),
  (
    'الاستخدام المقبول',
    'قد نوقف الحساب عند تكرار الطلبات الوهمية أو رفض الاستلام أو الإساءة للسائقين أو المتاجر.',
  ),
];
