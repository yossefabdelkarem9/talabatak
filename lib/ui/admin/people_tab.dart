import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import '../../data/admin_repository.dart';
import '../../data/catalog_repository.dart';
import '../../models/admin.dart';
import '../../models/app_user.dart';
import '../../models/catalog.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';
import 'staff_edit_screen.dart';
import 'staff_form_screen.dart';

class PeopleTab extends StatefulWidget {
  const PeopleTab({super.key});

  @override
  State<PeopleTab> createState() => _PeopleTabState();
}

class _PeopleTabState extends State<PeopleTab> {
  final _admin = sl<AdminRepository>();
  Role _role = Role.merchant;

  /// Changes after an edit so the paged lists read again.
  int _version = 0;

  Future<void> _add() async {
    final added = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => StaffFormScreen(role: _role)));
    if (added ?? false) setState(() => _version++);
  }

  Future<void> _edit(String uid, [Store? store]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => StaffEditScreen(uid: uid, store: store),
      ),
    );
    if (saved ?? false) setState(() => _version++);
  }

  Future<void> _setBlocked(String uid, String name, bool blocked) async {
    final yes = await confirm(
      context,
      title: blocked ? 'إيقاف «$name»؟' : 'إعادة تفعيل «$name»؟',
      message: blocked ? 'لن يستطيع استخدام التطبيق حتى تعيد تفعيله.' : null,
      action: blocked ? 'إيقاف' : 'تفعيل',
      danger: blocked,
    );
    if (!yes || !mounted) return;
    final done = await tryAction(context, () => _admin.setBlocked(uid, blocked), done: 'تم');
    if (done && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: _role == Role.customer
          ? null
          : FloatingActionButton.extended(
              heroTag: null,
              onPressed: _add,
              icon: const Icon(Icons.person_add_rounded),
              label: Text(_role == Role.merchant ? 'متجر جديد' : 'سائق جديد'),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SegmentedButton<Role>(
              segments: const [
                ButtonSegment(value: Role.merchant, label: Text('المتاجر')),
                ButtonSegment(value: Role.driver, label: Text('السائقون')),
                ButtonSegment(value: Role.customer, label: Text('العملاء')),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
          ),
          Expanded(
            child: PageWidth(
              child: switch (_role) {
                Role.merchant => PagedList<Store>(
                  key: const ValueKey('stores'),
                  id: _version,
                  pager: sl<CatalogRepository>().allStores,
                  empty: const MessageView(icon: Icons.storefront_rounded, title: 'لا توجد متاجر'),
                  itemBuilder: (_, s) => _PersonRow(
                    title: s.name,
                    subtitle: '${localPhone(s.phone)} • ${s.address}',
                    pill: !s.isApproved
                        ? const Pill('موقوف', color: AppColors.error)
                        : s.isOpen
                        ? const Pill('مفتوح', color: AppColors.success)
                        : const Pill('مغلق', color: AppColors.textSecondary),
                    blocked: !s.isApproved,
                    onToggle: () => _setBlocked(s.id, s.name, s.isApproved),
                    onTap: () => _edit(s.id, s),
                  ),
                ),
                Role.driver => StreamView<List<DriverInfo>>(
                  stream: _admin.watchDrivers,
                  builder: (_, drivers) => drivers.isEmpty
                      ? const MessageView(icon: Icons.delivery_dining_rounded, title: 'لا يوجد سائقون')
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                          itemCount: drivers.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (_, i) {
                            final d = drivers[i];
                            return _PersonRow(
                              title: d.name,
                              subtitle: d.reviewsCount == 0
                                  ? localPhone(d.phone)
                                  : '${localPhone(d.phone)} • ${d.rating.toStringAsFixed(1)} ★ (${d.reviewsCount})',
                              pill: !d.isActive
                                  ? const Pill('موقوف', color: AppColors.error)
                                  : d.activeOrderId != null
                                  ? const Pill('معه طلب', color: AppColors.orangeAccent)
                                  : d.isOnline
                                  ? const Pill('متاح', color: AppColors.success)
                                  : const Pill('غير متاح', color: AppColors.textSecondary),
                              blocked: !d.isActive,
                              onToggle: () => _setBlocked(d.id, d.name, d.isActive),
                              onTap: () => _edit(d.id),
                            );
                          },
                        ),
                ),
                _ => PagedList<AppUser>(
                  key: const ValueKey('customers'),
                  id: _version,
                  pager: _admin.customers,
                  empty: const MessageView(icon: Icons.groups_rounded, title: 'لا يوجد عملاء'),
                  itemBuilder: (_, u) => _PersonRow(
                    title: u.name.isEmpty ? 'بدون اسم' : u.name,
                    subtitle: [localPhone(u.phone), u.email].where((s) => s.isNotEmpty).join(' • '),
                    pill: u.isBlocked ? const Pill('موقوف', color: AppColors.error) : null,
                    blocked: u.isBlocked,
                    onToggle: () => _setBlocked(u.uid, u.name, !u.isBlocked),
                  ),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.title,
    required this.subtitle,
    required this.blocked,
    required this.onToggle,
    this.pill,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget? pill;
  final bool blocked;
  final VoidCallback onToggle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.titleMedium),
              Text(subtitle, style: AppTypography.bodySmall),
            ],
          ),
        ),
        ?pill,
        TextButton(
          onPressed: onToggle,
          child: Text(blocked ? 'تفعيل' : 'إيقاف', style: TextStyle(color: blocked ? null : AppColors.error)),
        ),
      ],
    ),
  );
}
