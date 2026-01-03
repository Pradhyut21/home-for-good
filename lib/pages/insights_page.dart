import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mapsreimagined/data/repository.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/theme.dart';

class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});
  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  final _repo = InMemoryInspectionRepository();
  bool _loading = true;
  List<PropertyModel> _props = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await _repo.listProperties();
    if (!mounted) return;
    setState(() {
      _props = p;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Comparative Insights'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.pop())),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: ListView(children: [
                Text('Benchmark properties and spot regional patterns (local, mock analytics).', style: text.bodyLarge),
                const SizedBox(height: 12),
                Wrap(spacing: 12, runSpacing: 12, children: [
                  _StatBox(label: 'Portfolio risk', value: _avgRisk(_props).toStringAsFixed(0) + '/100', icon: Icons.speed),
                  _StatBox(label: 'Total est. repairs', value: '\$' + _props.fold<double>(0, (s, p) => s + p.estimatedTotalCost).toStringAsFixed(0), icon: Icons.attach_money),
                  _StatBox(label: 'Avg failure probability', value: (_avgFailure(_props) * 100).toStringAsFixed(0) + '%', icon: Icons.trending_up),
                ]),
                const SizedBox(height: 16),
                _Section(title: 'Top tags', child: _topTags()),
                const SizedBox(height: 16),
                _Section(title: 'Regional patterns', child: _regionalPatterns()),
              ]),
            ),
    );
  }

  double _avgRisk(List<PropertyModel> p) => p.isEmpty ? 0 : p.map((e) => e.riskScore).reduce((a, b) => a + b) / p.length;
  double _avgFailure(List<PropertyModel> p) => p.isEmpty ? 0 : p.map((e) => e.averageFailureProbability).reduce((a, b) => a + b) / p.length;

  Widget _topTags() {
    final counts = <String, int>{};
    for (final p in _props) {
      for (final r in p.rooms) {
        for (final f in r.findings) {
          for (final t in f.tags) {
            counts[t.name] = (counts[t.name] ?? 0) + 1;
          }
        }
      }
    }
    final items = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final e in items.take(6)) Chip(label: Text('${e.key} • ${e.value}')),
    ]);
  }

  Widget _regionalPatterns() {
    // Naive: extract region tokens by last segment in address
    final counts = <String, int>{};
    for (final p in _props) {
      final parts = p.address.split(',');
      final region = parts.isNotEmpty ? parts.last.trim() : 'Unknown';
      counts[region] = (counts[region] ?? 0) + 1;
    }
    final items = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final e in items) ListTile(leading: const Icon(Icons.place), title: Text(e.key), trailing: Text('${e.value} props')),
    ]);
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _StatBox({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: colors.outline.withValues(alpha: 0.2))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: colors.primary),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge!.semiBold),
          Text(label, style: Theme.of(context).textTheme.labelLarge),
        ]),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium!.semiBold),
        const SizedBox(height: 8),
        child,
      ]),
    );
  }
}
