import 'package:flutter/material.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/theme.dart';

class RiskPill extends StatelessWidget {
  final double score; // 0-100
  const RiskPill({super.key, required this.score});

  @override
  Widget build(BuildContext context) {
    final severity = score >= 66
        ? Severity.high
        : score >= 33
            ? Severity.medium
            : Severity.low;
    final color = severity.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999), border: Border.all(color: color.withValues(alpha: 0.4))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(
          severity == Severity.high ? Icons.warning : severity == Severity.medium ? Icons.report_problem : Icons.check_circle,
          color: color,
          size: 16,
        ),
        const SizedBox(width: 6),
        Text('${score.toStringAsFixed(0)}', style: Theme.of(context).textTheme.labelMedium!.withColor(color).medium),
      ]),
    );
  }
}
