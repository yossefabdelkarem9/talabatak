import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

void showMessage(BuildContext context, String text, {bool isError = false}) {
  // A snack bar would hide behind an open sheet or dialog, unseen.
  if (isError && ModalRoute.of(context) is PopupRoute) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(text, style: AppTypography.bodyMedium),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('حسنًا'))],
      ),
    );
    return;
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text, style: AppTypography.bodyMedium.copyWith(color: Colors.white)),
        backgroundColor: isError ? const Color(0xFFB3261E) : const Color(0xFF1B5E20),
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// For taps outside an [AppButton] (switches, menu items).
Future<bool> tryAction(BuildContext context, Future<void> Function() action, {String? done}) async {
  try {
    await action();
    if (done != null && context.mounted) showMessage(context, done);
    return true;
  } catch (e, s) {
    final error = toAppException(e, s);
    if (context.mounted) showMessage(context, error.message, isError: true);
    return false;
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? message,
  String action = 'تأكيد',
  bool danger = false,
}) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, style: AppTypography.headlineSmall),
      content: message == null ? null : Text(message, style: AppTypography.bodyMedium),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('رجوع')),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action, style: TextStyle(color: danger ? AppColors.error : null)),
        ),
      ],
    ),
  );
  return yes ?? false;
}

/// Asks for one line of text. Returns null when cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String action = 'حفظ',
  String initial = '',
  int maxLength = 100,
  List<String> suggestions = const [],
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextDialog(
    title: title,
    label: label,
    action: action,
    initial: initial,
    maxLength: maxLength,
    suggestions: suggestions,
  ),
);

class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.label,
    required this.action,
    required this.initial,
    required this.maxLength,
    required this.suggestions,
  });

  final String title;
  final String label;
  final String action;
  final String initial;
  final int maxLength;
  final List<String> suggestions;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _text = TextEditingController(text: widget.initial);
  bool _missing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _text.text.trim();
    if (value.isEmpty) return setState(() => _missing = true);
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, style: AppTypography.headlineSmall),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.suggestions.isNotEmpty)
              Wrap(
                spacing: 8,
                children: [
                  for (final s in widget.suggestions)
                    ActionChip(
                      label: Text(s),
                      onPressed: () => setState(() {
                        _text.text = s;
                        _missing = false;
                      }),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              autofocus: true,
              maxLength: widget.maxLength,
              decoration: InputDecoration(
                labelText: widget.label,
                errorText: _missing ? 'هذه الخانة مطلوبة' : null,
              ),
              onChanged: (_) {
                if (_missing) setState(() => _missing = false);
              },
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
        TextButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}
