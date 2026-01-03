import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mapsreimagined/data/repository.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/services/ai_service.dart';
import 'package:mapsreimagined/widgets/gradient_button.dart';

class WorkspacePage extends StatefulWidget {
  const WorkspacePage({super.key});
  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage> {
  final _repo = InMemoryInspectionRepository();
  final _ai = MockAiService();
  List<PropertyModel> _properties = [];
  bool _loading = true;
  String _log = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final props = await _repo.listProperties();
    if (!mounted) return;
    setState(() {
      _properties = props;
      _loading = false;
    });
  }

  Future<void> _runClassification() async {
    setState(() => _log = 'Running classification on text/metadata...');
    await Future<void>.delayed(const Duration(milliseconds: 400));
    setState(() => _log = 'Classification complete (mock). Ready to wire Snowflake.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inspection Workspace'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.pop()),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  GradientButton(label: 'Classify Defects', icon: Icons.auto_awesome, onPressed: _runClassification),
                  const SizedBox(width: 12),
                  GradientButton(label: 'Aggregate Risk', icon: Icons.analytics, onPressed: () => setState(() => _log = 'Aggregated risk scores (mock).')),
                  const SizedBox(width: 12),
                  GradientButton(label: 'Generate Summaries', icon: Icons.summarize, onPressed: () => setState(() => _log = 'Summaries ready (mock).')),
                ]),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: _properties.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final p = _properties[i];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2))),
                        child: Row(children: [
                          Expanded(child: Text(p.name)),
                          Text('${p.riskScore.toStringAsFixed(0)}/100'),
                          IconButton(icon: const Icon(Icons.open_in_new), onPressed: () => context.push('/property/${p.id}')),
                        ]),
                      );
                    },
                  ),
                ),
                if (_log.isNotEmpty) Text(_log, style: Theme.of(context).textTheme.bodyMedium),
              ]),
            ),
    );
  }
}
