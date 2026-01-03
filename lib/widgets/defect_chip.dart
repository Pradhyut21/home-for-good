import 'package:flutter/material.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/theme.dart';

class DefectChip extends StatelessWidget {
  final DefectTag tag;
  const DefectChip(this.tag, {super.key});

  String get _label => switch (tag) {
        DefectTag.crack => 'Crack',
        DefectTag.leak => 'Leak',
        DefectTag.damp => 'Damp',
        DefectTag.wiring => 'Wiring',
        DefectTag.finishing => 'Finishing',
        DefectTag.structural => 'Structural',
        DefectTag.ok => 'OK',
      };

  IconData get _icon => switch (tag) {
        DefectTag.crack => Icons.grain,
        DefectTag.leak => Icons.water_damage,
        DefectTag.damp => Icons.water_drop,
        DefectTag.wiring => Icons.electrical_services,
        DefectTag.finishing => Icons.build,
        DefectTag.structural => Icons.foundation,
        DefectTag.ok => Icons.check,
      };

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(_icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(_label, style: Theme.of(context).textTheme.labelMedium!.withColor(color)),
      ]),
    );
  }
}
