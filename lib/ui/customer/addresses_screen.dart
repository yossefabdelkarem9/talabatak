import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/address.dart';
import '../../state/address_book.dart';
import '../router.dart';
import '../widgets/common.dart';
import '../widgets/feedback.dart';

/// Tapping an address chooses it for the next order.
class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final book = context.watch<AddressBook>();
    return Scaffold(
      appBar: AppBar(title: const Text('عناويني')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.addressForm),
        icon: const Icon(Icons.add_location_alt_rounded),
        label: const Text('عنوان جديد'),
      ),
      body: _body(context, book),
    );
  }

  Widget _body(BuildContext context, AddressBook book) {
    if (book.error != null) return MessageView.error(book.error!, onRetry: book.reload);
    if (book.isLoading) return const LoadingView();
    if (book.items.isEmpty) {
      return const MessageView(
        icon: Icons.location_off_rounded,
        title: 'لا توجد عناوين',
        message: 'أضف عنوانًا ليصل إليك السائق',
      );
    }
    return PageWidth(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: book.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) => _AddressCard(book: book, address: book.items[i]),
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.book, required this.address});

  final AddressBook book;
  final Address address;

  @override
  Widget build(BuildContext context) {
    final selected = book.selected?.id == address.id;
    return Panel(
      onTap: () {
        book.select(address.id);
        if (context.canPop()) context.pop();
      },
      child: Row(
        children: [
          Icon(
            selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
            color: selected ? AppColors.electricBlue : AppColors.textTertiary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    Text(address.label, style: AppTypography.titleMedium),
                    if (address.isDefault) const Pill('الأساسي'),
                  ],
                ),
                Text(address.full, style: AppTypography.bodySmall),
              ],
            ),
          ),
          PopupMenuButton<VoidCallback>(
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: () => context.push(Routes.addressForm, extra: address),
                child: const Text('تعديل'),
              ),
              if (!address.isDefault)
                PopupMenuItem(
                  value: () => tryAction(context, () => book.setDefault(address)),
                  child: const Text('اجعله الأساسي'),
                ),
              PopupMenuItem(value: () => _delete(context), child: const Text('حذف')),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final yes = await confirm(context, title: 'حذف «${address.label}»؟', action: 'حذف', danger: true);
    if (yes && context.mounted) await tryAction(context, () => book.delete(address));
  }
}
