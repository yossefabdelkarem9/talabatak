import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import 'common.dart';

typedef Bar = ({String label, double value});

/// Only the part of the day that had orders, never less than the usual hours.
List<Bar> hourBars(List<int> hours) {
  if (hours.isEmpty) return const [];
  final used = [
    for (var h = 0; h < 24; h++)
      if (hours[h] > 0) h,
  ];
  final from = used.isEmpty || used.first > 9 ? 9 : used.first;
  return [for (var h = from; h < 24; h++) (label: '$h', value: hours[h].toDouble())];
}

/// Bars over time in one colour. Touching (or pointing at) the chart shows the
/// exact value of the bar under the finger.
class BarChart extends StatefulWidget {
  const BarChart({
    super.key,
    required this.title,
    required this.bars,
    required this.format,
    this.height = 140,
  });

  final String title;
  final List<Bar> bars;
  final String Function(double value) format;
  final double height;

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _selected;

  void _select(Offset at, double width) {
    final n = widget.bars.length;
    // Time runs from right to left, like the text.
    final i = ((width - at.dx) / width * n).floor().clamp(0, n - 1);
    if (i != _selected) setState(() => _selected = i);
  }

  @override
  Widget build(BuildContext context) {
    final bars = widget.bars;
    final top = bars.fold(0.0, (m, b) => b.value > m ? b.value : m);
    final total = bars.fold(0.0, (sum, b) => sum + b.value);
    final selected = _selected != null && _selected! < bars.length ? bars[_selected!] : null;
    final every = (bars.length / 6).ceil();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(widget.title, style: AppTypography.titleMedium)),
              Text(
                selected == null
                    ? 'الإجمالي ${widget.format(total)}'
                    : '${selected.label}: ${widget.format(selected.value)}',
                style: AppTypography.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (top == 0)
            SizedBox(
              height: widget.height,
              child: Center(child: Text('لا توجد بيانات في هذه الفترة', style: AppTypography.bodySmall)),
            )
          else ...[
            LayoutBuilder(
              builder: (_, box) => MouseRegion(
                onHover: (e) => _select(e.localPosition, box.maxWidth),
                onExit: (_) => setState(() => _selected = null),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (e) => _select(e.localPosition, box.maxWidth),
                  onHorizontalDragUpdate: (e) => _select(e.localPosition, box.maxWidth),
                  child: CustomPaint(
                    size: Size(box.maxWidth, widget.height),
                    painter: _BarsPainter(bars, top, _selected),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < bars.length; i += every)
                  Expanded(
                    // The last label covers fewer bars when they do not divide evenly.
                    flex: i + every > bars.length ? bars.length - i : every,
                    child: Text(bars[i].label, style: AppTypography.caption, maxLines: 1, softWrap: false),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.bars, this.top, this.selected);

  final List<Bar> bars;
  final double top;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (final y in [0.0, size.height / 2, size.height]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final slot = size.width / bars.length;
    final width = (slot - 2).clamp(1.0, 28.0);
    for (final (i, bar) in bars.indexed) {
      if (bar.value <= 0) continue;
      final height = (bar.value / top * size.height).clamp(2.0, size.height);
      final centre = size.width - slot * (i + 0.5);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(centre - width / 2, size.height - height, width, height),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        Paint()..color = i == selected ? AppColors.electricBlueLight : AppColors.electricBlue,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.bars != bars || old.selected != selected || old.top != top;
}

typedef Ranking = ({String name, double value, String detail});

/// The best of something: a name, its value, and a bar for its size.
class RankList extends StatelessWidget {
  const RankList({super.key, required this.title, required this.rows, required this.format, this.show = 5});

  final String title;

  /// Largest first.
  final List<Ranking> rows;
  final String Function(double value) format;
  final int show;

  @override
  Widget build(BuildContext context) {
    final top = rows.isEmpty ? 0.0 : rows.first.value;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.titleMedium),
          const SizedBox(height: 8),
          if (rows.isEmpty) Text('لا توجد بيانات في هذه الفترة', style: AppTypography.bodySmall),
          for (final (i, r) in rows.take(show).indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('${i + 1}. ${r.name}', style: AppTypography.bodyMedium)),
                      const SizedBox(width: 8),
                      Text('${format(r.value)} • ${r.detail}', style: AppTypography.bodySmall),
                    ],
                  ),
                  const SizedBox(height: 4),
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: top == 0 ? 0 : (r.value / top).clamp(0.01, 1),
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppColors.electricBlue,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One number of a report, with its change from the period before.
class StatTile extends StatelessWidget {
  const StatTile(this.label, this.value, {super.key, this.now, this.before, this.lessIsBetter = false});

  final String label;
  final String value;
  final num? now;
  final num? before;
  final bool lessIsBetter;

  @override
  Widget build(BuildContext context) {
    final change = now == null || before == null || before == 0 ? null : ((now! / before! - 1) * 100).round();
    final good = change != null && (change > 0) != lessIsBetter;
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.bodySmall),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: AppTypography.headlineMedium),
          ),
          if (change != null)
            Text(
              change == 0
                  ? 'مثل الفترة السابقة'
                  : '${change > 0 ? '▲' : '▼'} ${change.abs()}% عن الفترة السابقة',
              style: AppTypography.caption.copyWith(
                color: change == 0
                    ? AppColors.textSecondary
                    : good
                    ? AppColors.success
                    : AppColors.error,
              ),
            ),
        ],
      ),
    );
  }
}

/// Tiles side by side: two on a phone, more on a wide screen.
class TileGrid extends StatelessWidget {
  const TileGrid(this.tiles, {super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final columns = box.maxWidth < 480 ? 2 : 3;
      final width = (box.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final t in tiles) SizedBox(width: width, child: t)],
      );
    },
  );
}
