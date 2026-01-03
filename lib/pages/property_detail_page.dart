import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mapsreimagined/data/repository.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/services/ai_service.dart';
import 'package:mapsreimagined/widgets/defect_chip.dart';
import 'package:mapsreimagined/widgets/gradient_button.dart';
import 'package:mapsreimagined/widgets/risk_pill.dart';
import 'package:mapsreimagined/theme.dart';
import 'package:mapsreimagined/widgets/media_image.dart';

class PropertyDetailPage extends StatefulWidget {
  final String propertyId;
  const PropertyDetailPage({super.key, required this.propertyId});

  @override
  State<PropertyDetailPage> createState() => _PropertyDetailPageState();
}

class _PropertyDetailPageState extends State<PropertyDetailPage> with SingleTickerProviderStateMixin {
  final _repo = InMemoryInspectionRepository();
  final _ai = SmartAiService();
  PropertyModel? _property;
  bool _loading = true;
  String? _summary;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final p = await _repo.getProperty(widget.propertyId);
    setState(() => _property = p);
    if (p != null) _summary = await _ai.summarizeProperty(p);
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final p = _property;
    if (p == null) return const Scaffold(body: Center(child: Text('Property not found')));
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final totalFindings = p.rooms.fold<int>(0, (acc, r) => acc + r.findings.length);

    return Scaffold(
      appBar: AppBar(
        title: Text(p.name),
        leading: IconButton(icon: const Icon(Icons.arrow_back), color: colors.primary, onPressed: () => context.pop()),
        actions: [
          IconButton(
            tooltip: 'AI Assistant',
            icon: const Icon(Icons.smart_toy),
            onPressed: () => _openAssistant(p),
          ),
          IconButton(
            tooltip: 'Export CSV',
            icon: const Icon(Icons.download),
            onPressed: () => _exportCsv(p),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [Tab(text: 'Overview'), Tab(text: 'Rooms'), Tab(text: 'Media'), Tab(text: 'Notes')],
        ),
      ),
      body: TabBarView(controller: _tabController, children: [
        // Overview
        Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(children: [
            if (p.image != null) ...[
              ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset(p.image!, height: 180, width: double.infinity, fit: BoxFit.cover)),
              const SizedBox(height: 12),
            ],
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.address, style: text.bodyLarge),
                  const SizedBox(height: 8),
                  Text('Last updated • ${p.lastUpdated}'),
                ]),
              ),
              RiskPill(score: p.riskScore),
            ]),
            const SizedBox(height: 16),
            _SummaryCard(summary: _summary ?? 'Generating summary...'),
            const SizedBox(height: 16),
            // Insights card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: colors.outline.withValues(alpha: 0.2))),
              child: Row(children: [
                Icon(Icons.auto_graph, color: colors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Predictive insights', style: text.titleMedium!.semiBold),
                    const SizedBox(height: 6),
                    Wrap(spacing: 16, children: [
                      Row(children: [Icon(Icons.attach_money, color: colors.primary, size: 18), const SizedBox(width: 6), Text('Est. total cost ~ \$${p.estimatedTotalCost.toStringAsFixed(0)}')]),
                      Row(children: [Icon(Icons.trending_up, color: colors.primary, size: 18), const SizedBox(width: 6), Text('Avg failure ${(p.averageFailureProbability * 100).toStringAsFixed(0)}%')]),
                    ]),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              _OverviewStat(icon: Icons.home, label: 'Rooms', value: '${p.rooms.length}'),
              const SizedBox(width: 16),
              _OverviewStat(icon: Icons.report, label: 'Findings', value: '$totalFindings'),
            ]),
          ]),
        ),
        // Rooms (Planner)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Row(children: [
              ElevatedButton.icon(
                onPressed: () => _addRoom(p.id),
                icon: const Icon(Icons.add),
                label: const Text('Add Room'),
              ),
              const SizedBox(width: 8),
              Text('Drag to reorder rooms', style: text.labelLarge!.withColor(colors.onSurfaceVariant)),
            ]),
            const SizedBox(height: 8),
            Expanded(
              child: ReorderableListView.builder(
                itemCount: p.rooms.length,
                onReorder: (oldI, newI) => _reorderRooms(p.id, oldI, newI),
                itemBuilder: (context, i) {
                  final r = p.rooms[i];
                  final issues = r.findings;
                  return InkWell(
                    key: ValueKey(r.id),
                    onTap: () => context.push('/property/${p.id}/room/${r.id}'),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: colors.outline.withValues(alpha: 0.2))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(r.name, style: text.titleMedium!.semiBold)),
                          IconButton(
                            tooltip: 'Quick defect',
                            icon: const Icon(Icons.bolt),
                            onPressed: () => _quickAddFinding(propertyId: p.id, room: r),
                          ),
                          const Icon(Icons.drag_indicator),
                        ]),
                        const SizedBox(height: 8),
                        if (issues.isEmpty)
                          Text('No findings yet. Tap Quick defect to add.', style: text.labelMedium!.withColor(colors.onSurfaceVariant))
                        else
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final f in issues) ...[
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                Container(width: 8, height: 8, decoration: BoxDecoration(color: f.severity.color, shape: BoxShape.circle)),
                                const SizedBox(width: 6),
                                Text(f.title, style: text.labelLarge),
                              ]),
                            ],
                          ]),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
        // Media
        Padding(
          padding: const EdgeInsets.all(16),
          child: Builder(builder: (context) {
            final mediaItems = p.rooms
                .expand((RoomModel r) => r.findings)
                .expand((FindingModel f) => f.media)
                .toList();
            return GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8),
              itemCount: mediaItems.length,
              itemBuilder: (context, i) {
                final m = mediaItems[i];
                return ClipRRect(borderRadius: BorderRadius.circular(12), child: MediaImage(media: m, fit: BoxFit.cover));
              },
            );
          }),
        ),
        // Notes
        Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(children: [
            for (final r in p.rooms)
              for (final f in r.findings)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: colors.outline.withValues(alpha: 0.2))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${r.name}: ${f.title}', style: text.titleSmall!.semiBold),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [for (final t in f.tags) DefectChip(t)]),
                    if (f.notes != null) ...[
                      const SizedBox(height: 8),
                      Text(f.notes!, style: text.bodyMedium),
                    ]
                  ]),
                )
          ]),
        ),
      ]),
    );
  }
}

extension on _PropertyDetailPageState {
  Future<void> _openAssistant(PropertyModel p) async {
    String? output;
    bool loading = true;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(builder: (context, setM) {
          Future<void> run() async {
            setM(() => loading = true);
            final s = await _ai.summarizeProperty(p);
            setM(() {
              output = s;
              loading = false;
            });
          }
          ;
          if (loading && output == null) {
            // kick off once
            Future.microtask(run);
          }
          final colors = Theme.of(context).colorScheme;
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.smart_toy, color: colors.primary),
                  const SizedBox(width: 8),
                  Text('AI Assistant', style: Theme.of(context).textTheme.titleLarge!.semiBold),
                  const Spacer(),
                  IconButton(onPressed: loading ? null : run, icon: const Icon(Icons.refresh)),
                ]),
                const SizedBox(height: 8),
                if (loading) const LinearProgressIndicator(minHeight: 2),
                if (output != null) ...[
                  const SizedBox(height: 8),
                  Text(output!, style: Theme.of(context).textTheme.bodyLarge),
                ],
              ]),
            ),
          );
        });
      },
    );
  }
  Future<void> _addRoom(String propertyId) async {
    final nameCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Room'),
        content: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Room name', prefixIcon: Icon(Icons.meeting_room))),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await _repo.addRoom(propertyId: propertyId, name: nameCtrl.text.trim());
              if (!context.mounted) return;
              Navigator.of(context).pop();
              await _load();
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _reorderRooms(String propertyId, int oldIndex, int newIndex) async {
    await _repo.reorderRooms(propertyId: propertyId, oldIndex: oldIndex, newIndex: newIndex);
    await _load();
  }

  Future<void> _quickAddFinding({required String propertyId, required RoomModel room}) async {
    final titleCtrl = TextEditingController(text: 'New issue');
    final notesCtrl = TextEditingController();
    Severity selected = Severity.low;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Quick defect • ${room.name}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
          const SizedBox(height: 8),
          TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Notes')),
          const SizedBox(height: 8),
          StatefulBuilder(builder: (context, setM) => DropdownButton<Severity>(
                value: selected,
                onChanged: (v) => setM(() => selected = v ?? Severity.low),
                items: [for (final s in Severity.values) DropdownMenuItem(value: s, child: Text(s.name))],
              )),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              final f = FindingModel(id: 'f_${DateTime.now().millisecondsSinceEpoch}', title: titleCtrl.text.trim(), notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(), tags: const [DefectTag.ok], severity: selected, media: const []);
              await _repo.addFinding(propertyId: propertyId, roomId: room.id, finding: f);
              if (!context.mounted) return;
              Navigator.of(context).pop();
              await _load();
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportCsv(PropertyModel p) async {
    // Build CSV content
    final buffer = StringBuffer();
    buffer.writeln('Property,Address,Risk,Room,Finding,Severity,Tags');
    for (final r in p.rooms) {
      if (r.findings.isEmpty) {
        buffer.writeln('${p.name},${p.address},${p.riskScore.toStringAsFixed(0)},${r.name},,,');
      } else {
        for (final f in r.findings) {
          buffer.writeln('${p.name},${p.address},${p.riskScore.toStringAsFixed(0)},${r.name},"${f.title}",${f.severity.name},"${f.tags.map((e) => e.name).join(' ')}"');
        }
      }
    }
    if (!mounted) return;
    final csv = buffer.toString();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('CSV Export'),
        content: SizedBox(
          width: 600,
          child: SelectableText(csv),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
        ],
      ),
    );
  }
}


class _SummaryCard extends StatelessWidget {
  final String summary;
  const _SummaryCard({required this.summary});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(colors: [colors.primaryContainer, colors.surfaceContainerHighest], begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: colors.outline.withValues(alpha: 0.1)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.auto_awesome, color: colors.onPrimaryContainer),
        const SizedBox(width: 12),
        Expanded(child: Text(summary, style: Theme.of(context).textTheme.bodyLarge)),
        const SizedBox(width: 12),
        GradientButton(label: 'Re-run', icon: Icons.refresh, onPressed: () {}),
      ]),
    );
  }
}

class _OverviewStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _OverviewStat({required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: colors.outline.withValues(alpha: 0.2))),
        child: Row(children: [Icon(icon, color: colors.primary), const SizedBox(width: 12), Text(value, style: Theme.of(context).textTheme.titleLarge!.semiBold), const SizedBox(width: 6), Text(label)],),
      ),
    );
  }
}
