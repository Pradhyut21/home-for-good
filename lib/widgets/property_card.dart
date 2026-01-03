import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/theme.dart';
import 'package:mapsreimagined/widgets/risk_pill.dart';
import 'package:mapsreimagined/widgets/gradient_button.dart';

class PropertyCard extends StatelessWidget {
  final PropertyModel property;
  const PropertyCard({super.key, required this.property});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final totalFindings = property.rooms.fold<int>(0, (acc, r) => acc + r.findings.length);
    return InkWell(
      onTap: () => context.push('/property/${property.id}'),
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (property.image != null) ...[
              ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset(property.image!, height: 120, width: double.infinity, fit: BoxFit.cover)),
              const SizedBox(height: 12),
            ],
            Row(children: [
              Expanded(child: _TitleSubtitle(title: property.name, subtitle: property.address)),
              RiskPill(score: property.riskScore),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _Stat(icon: Icons.home, label: 'Rooms', value: '${property.rooms.length}'),
              const SizedBox(width: 16),
              _Stat(icon: Icons.report, label: 'Findings', value: '$totalFindings'),
              const SizedBox(width: 16),
              _Stat(icon: Icons.attach_money, label: 'Est. Cost', value: '\$${property.estimatedTotalCost.toStringAsFixed(0)}'),
              const Spacer(),
              GradientButton(label: 'Open', icon: Icons.arrow_outward, onPressed: () => context.push('/property/${property.id}')),
            ]),
            const SizedBox(height: 8),
            if (property.rooms.isNotEmpty && property.rooms.expand((r) => r.findings).isNotEmpty)
              Row(children: [
                Icon(Icons.trending_up, size: 16, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                Text('Avg failure ${(property.averageFailureProbability * 100).toStringAsFixed(0)}%', style: Theme.of(context).textTheme.labelMedium),
              ])
            else
              Row(children: [
                Icon(Icons.check_circle, size: 16, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                Text('No issues found', style: Theme.of(context).textTheme.labelMedium),
              ]),
          ]),
        ),
      ),
    );
  }
}

class _TitleSubtitle extends StatelessWidget {
  final String title;
  final String subtitle;
  const _TitleSubtitle({required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: text.titleLarge!.semiBold),
      const SizedBox(height: 4),
      Text(subtitle, style: text.bodyMedium!.withColor(Theme.of(context).colorScheme.onSurfaceVariant)),
    ]);
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _Stat({required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(children: [
      Container(
        decoration: BoxDecoration(gradient: AppGradients.primary, borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.all(8),
        child: Icon(icon, size: 16, color: colors.onPrimary),
      ),
      const SizedBox(width: 8),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: Theme.of(context).textTheme.titleMedium!.semiBold),
        Text(label, style: Theme.of(context).textTheme.labelSmall!.withColor(colors.onSurfaceVariant)),
      ]),
    ]);
  }
}
