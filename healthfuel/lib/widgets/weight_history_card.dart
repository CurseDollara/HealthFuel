import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import 'hf_ui.dart';

class WeightHistoryCard extends StatelessWidget {
  final List<WeightMeasurement> history;
  const WeightHistoryCard({super.key, required this.history});

  String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year}';

  @override
  Widget build(BuildContext context) {
    final sorted = [...history]..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
    final recent = sorted.length > 30 ? sorted.sublist(sorted.length - 30) : sorted;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const HfSection('История веса', icon: Icons.show_chart_rounded),
            if (recent.length < 2)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('График появится после двух измерений.'),
              )
            else ...[
              const SizedBox(height: 16),
              Text('Последние ${recent.length} измерений, кг', style: Theme.of(context).textTheme.bodySmall),
              SizedBox(
                height: 150,
                width: double.infinity,
                child: CustomPaint(
                  painter: _WeightPainter(recent, Theme.of(context).colorScheme.primary,
                      Theme.of(context).colorScheme.outlineVariant),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_date(recent.first.measuredAt)),
                  Text(_date(recent.last.measuredAt)),
                ],
              ),
            ],
            if (sorted.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Все измерения (${sorted.length})'),
                children: sorted.reversed.map((item) => ListTile(
                  leading: const HfIconTile(Icons.scale_outlined, size: 36),
                  title: Text('${hfNumber(item.weight)} кг'),
                  subtitle: Text(_date(item.measuredAt)),
                )).toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class _WeightPainter extends CustomPainter {
  final List<WeightMeasurement> points;
  final Color lineColor;
  final Color gridColor;

  _WeightPainter(this.points, this.lineColor, this.gridColor);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.width < 64 || size.height < 50) return;
    final values = points.map((p) => p.weight).toList();
    final lower = values.reduce((a, b) => math.min(a, b).toDouble());
    final upper = values.reduce((a, b) => math.max(a, b).toDouble());
    final range = math.max(upper - lower, 1.0).toDouble();
    final left = 44.0, right = size.width - 12, top = 14.0, bottom = size.height - 15;
    final textStyle = TextStyle(color: lineColor, fontSize: 10);
    final axis = Paint()..color = gridColor..strokeWidth = 1;
    final pen = Paint()..color = lineColor..strokeWidth = 2..style = PaintingStyle.stroke;
    final dot = Paint()..color = lineColor;
    final path = Path();
    for (final fraction in [0.0, 0.5, 1.0]) {
      final y = bottom - fraction * (bottom - top);
      canvas.drawLine(Offset(left, y), Offset(right, y), axis);
      final tp = TextPainter(
        text: TextSpan(text: (lower + fraction * range).toStringAsFixed(1), style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }
    final start = points.first.measuredAt.millisecondsSinceEpoch;
    final span = points.last.measuredAt.millisecondsSinceEpoch - start;
    for (var i = 0; i < points.length; i++) {
      final xFraction = span > 0
          ? (points[i].measuredAt.millisecondsSinceEpoch - start) / span
          : i / (points.length - 1);
      final x = left + xFraction * (right - left);
      final y = bottom - (points[i].weight - lower) / range * (bottom - top);
      if (i == 0) {path.moveTo(x, y);} else {path.lineTo(x, y);}
      canvas.drawCircle(Offset(x, y), 3, dot);
    }
    canvas.drawPath(path, pen);
  }

  @override
  bool shouldRepaint(covariant _WeightPainter old) =>
      old.points != points || old.lineColor != lineColor || old.gridColor != gridColor;
}
