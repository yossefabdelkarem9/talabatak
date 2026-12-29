import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/catalog_repository.dart';
import '../../data/order_repository.dart';
import '../../models/catalog.dart';
import '../../models/order.dart';
import '../../models/parse.dart';
import '../../models/search_index.dart';
import '../customer/widgets/product_widgets.dart';
import '../shared/options_picker.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';

enum _Action {
  keep('متوفر'),
  quantity('كمية أقل'),
  remove('غير متوفر'),
  replace('بديل');

  const _Action(this.label);
  final String label;
}

typedef _Substitute = ({Product product, List<Selection> selection, double price});

class _Line {
  _Line(this.item) : quantity = item.quantity;

  final OrderItem item;
  _Action action = _Action.keep;
  int quantity;
  _Substitute? substitute;

  double get total => switch (action) {
    _Action.keep => item.total,
    _Action.quantity => item.price * quantity,
    _Action.remove => 0,
    _Action.replace => (substitute?.price ?? 0) * quantity,
  };
}

/// The store marks what is missing and what it offers instead. The customer
/// then accepts or refuses the whole change.
class ChangeOrderScreen extends StatefulWidget {
  const ChangeOrderScreen({super.key, required this.order, required this.storeId});

  final StoreOrder order;
  final String storeId;

  @override
  State<ChangeOrderScreen> createState() => _ChangeOrderScreenState();
}

class _ChangeOrderScreenState extends State<ChangeOrderScreen> {
  final _orders = sl<OrderRepository>();
  late final _changeId = _orders.newOrderId();
  late final _lines = [for (final i in widget.order.items) _Line(i)];
  final _note = TextEditingController();
  bool _soldOut = true;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Iterable<_Line> get _changed => _lines.where((l) => l.action != _Action.keep);

  /// This customer already agreed to plain removals.
  bool get _needsAnswer => !widget.order.removeMissing || _lines.any((l) => l.action == _Action.replace);

  Future<void> _choose(_Line line, _Action action) async {
    if (action == _Action.replace) {
      final picked = await _pickSubstitute(context, widget.storeId, line.item);
      if (picked == null || !mounted) return;
      line
        ..substitute = picked
        ..quantity = line.item.quantity;
    }
    setState(() {
      line.action = action;
      if (action == _Action.quantity) line.quantity = line.item.quantity - 1;
    });
  }

  Future<void> _send() async {
    if (_lines.every((l) => l.action == _Action.remove)) {
      throw const AppException('لا يتبقى أي صنف. ارجع واعتذر عن الطلب بدلًا من تعديله.');
    }
    await _orders.proposeChange(
      widget.order.orderId,
      changeId: _changeId,
      soldOut: _soldOut,
      note: _note.text.trim(),
      changes: <Json>[
        for (final (i, l) in _lines.indexed)
          if (l.action != _Action.keep)
            {
              'index': i,
              'action': l.action.name,
              if (l.action != _Action.remove) 'quantity': l.quantity,
              if (l.action == _Action.replace) ...{
                'productId': l.substitute!.product.id,
                'options': [
                  for (final s in l.substitute!.selection) {'group': s.group, 'choice': s.choice},
                ],
              },
            },
      ],
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final before = widget.order.subtotal;
    final after = roundMoney(_lines.fold(0.0, (sum, l) => sum + l.total));
    return Scaffold(
      appBar: AppBar(title: Text('صنف ناقص • طلب ${widget.order.code}')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              widget.order.removeMissing
                  ? 'اختار العميل حذف الناقص دون الرجوع إليه. البديل فقط يحتاج موافقته.'
                  : 'حدّد الأصناف الناقصة. لن يتغيّر الطلب إلا بعد موافقة العميل.',
              style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            for (final l in _lines) Padding(padding: const EdgeInsets.only(bottom: 12), child: _lineCard(l)),
            if (_lines.any((l) => l.action == _Action.remove || l.action == _Action.replace))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('أخفِ الصنف الناقص من المنيو'),
                subtitle: const Text('حتى لا يطلبه عميل آخر. فعّله من المنيو عندما يتوفر'),
                value: _soldOut,
                onChanged: (v) => setState(() => _soldOut = v),
              ),
            TextField(
              controller: _note,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'رسالة للعميل (اختياري)'),
            ),
            Panel(
              child: Column(
                children: [
                  InfoRow('قيمة الأصناف قبل التعديل', money(before)),
                  InfoRow('بعد التعديل', money(after), strong: true),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AppButton(
            label: _needsAnswer ? 'إرسال للعميل للموافقة' : 'تعديل الطلب وبدء التجهيز',
            onPressed: _changed.isEmpty ? null : _send,
          ),
        ),
      ),
    );
  }

  Widget _lineCard(_Line l) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ItemTitle(l.item),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final a in _Action.values)
              if (a != _Action.quantity || l.item.quantity > 1)
                ChoiceChip(label: Text(a.label), selected: l.action == a, onSelected: (_) => _choose(l, a)),
          ],
        ),
        if (l.action == _Action.replace) ...[
          const SizedBox(height: 8),
          InfoRow(
            'البديل: ${l.substitute!.product.name}'
            '${l.substitute!.selection.isEmpty ? '' : ' (${l.substitute!.selection.map((s) => s.choice).join('، ')})'}',
            money(l.substitute!.price),
          ),
        ],
        if (l.action == _Action.replace || l.action == _Action.quantity)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: QuantityStepper(
              value: l.quantity,
              min: 1,
              max: l.action == _Action.quantity ? l.item.quantity - 1 : null,
              onChanged: (v) => setState(() => l.quantity = v),
            ),
          ),
      ],
    ),
  );
}

/// Quantity, name and price of what the customer ordered.
class ItemTitle extends StatelessWidget {
  const ItemTitle(this.item, {super.key});

  final OrderItem item;

  @override
  Widget build(BuildContext context) => InfoRow(
    '${item.quantity}× ${item.name}${item.options.isEmpty ? '' : ' (${item.options.join('، ')})'}',
    money(item.total),
  );
}

Future<_Substitute?> _pickSubstitute(BuildContext context, String storeId, OrderItem missing) =>
    showModalBottomSheet<_Substitute>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _SubstituteSheet(storeId: storeId, missing: missing),
    );

class _SubstituteSheet extends StatefulWidget {
  const _SubstituteSheet({required this.storeId, required this.missing});

  final String storeId;
  final OrderItem missing;

  @override
  State<_SubstituteSheet> createState() => _SubstituteSheetState();
}

class _SubstituteSheetState extends State<_SubstituteSheet> {
  String _query = '';
  Product? _product;
  List<Selection> _selection = const [];

  void _done(Product p, List<Selection> selection) => Navigator.pop(context, (
    product: p,
    selection: selection,
    price: roundMoney(p.unitPrice + (p.optionsPrice(selection) ?? 0)),
  ));

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.8,
    child: Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: _product == null ? _list() : _options(_product!),
    ),
  );

  Widget _options(Product p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(p.name, style: AppTypography.headlineSmall),
      Expanded(
        child: SingleChildScrollView(
          child: OptionsPicker(
            product: p,
            selection: _selection,
            onChanged: (s) => setState(() => _selection = s),
          ),
        ),
      ),
      AppButton(
        label: 'اختيار البديل',
        onPressed: p.optionsPrice(_selection) == null ? null : () async => _done(p, _selection),
      ),
    ],
  );

  Widget _list() => StreamView<List<Product>>(
    stream: () => sl<CatalogRepository>().watchProducts(widget.storeId),
    builder: (_, all) {
      final words = normalizeArabic(_query);
      final section = all.where((p) => p.id == widget.missing.productId).firstOrNull?.section;
      final list =
          all
              .where(
                (p) =>
                    p.isAvailable &&
                    p.id != widget.missing.productId &&
                    normalizeArabic(p.name).contains(words),
              )
              .toList()
            // Similar items first.
            ..sort((a, b) => (a.section == section ? 0 : 1) - (b.section == section ? 0 : 1));
      return Column(
        children: [
          Text('بديل «${widget.missing.name}»', style: AppTypography.headlineSmall),
          const SizedBox(height: 12),
          TextField(
            decoration: const InputDecoration(labelText: 'بحث في المنيو', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() => _query = v),
          ),
          Expanded(
            child: list.isEmpty
                ? const MessageView(icon: Icons.search_off_rounded, title: 'لا يوجد صنف مطابق')
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) => ListTile(
                      title: Text(list[i].name),
                      subtitle: Text(list[i].section),
                      trailing: Text(money(list[i].unitPrice), style: AppTypography.titleMedium),
                      onTap: () => list[i].options.isEmpty
                          ? _done(list[i], const [])
                          : setState(() {
                              _product = list[i];
                              _selection = firstSelection(list[i]);
                            }),
                    ),
                  ),
          ),
        ],
      );
    },
  );
}
