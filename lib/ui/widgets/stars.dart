import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Five stars. With [onChanged] they are buttons, otherwise only a picture.
class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.onChanged, this.size = 18});

  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: onChanged == null ? '$value من 5 نجوم' : null,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          if (onChanged == null)
            Icon(_icon(i), size: size, color: AppColors.warning)
          else
            IconButton(
              tooltip: '$i من 5',
              onPressed: () => onChanged!(i),
              icon: Icon(_icon(i), size: size, color: AppColors.warning),
            ),
      ],
    ),
  );

  IconData _icon(int i) => i <= value ? Icons.star_rounded : Icons.star_outline_rounded;
}
