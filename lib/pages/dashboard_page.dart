import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:mapsreimagined/data/repository.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:go_router/go_router.dart';
import 'package:mapsreimagined/theme.dart';
import 'package:mapsreimagined/widgets/gradient_button.dart';
import 'package:mapsreimagined/widgets/property_card.dart';
import 'package:mapsreimagined/widgets/section_header.dart';
import 'package:mapsreimagined/services/ai_service.dart';
import 'package:mapsreimagined/services/semantic_search.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _repo = InMemoryInspectionRepository();
  final _ai = SmartAiService();
  bool _loading = true;
  List<PropertyModel> _properties = [];
  String _query = '';
  String _riskFilter = 'all'; // all, low, medium, high
  Set<DefectTag> _tagFilters = <DefectTag>{};
  String _sort = 'recent'; // recent, risk_desc, risk_asc, name
  double? _minRisk;
  double? _maxRisk;
  late StreamSubscription<List<PropertyModel>> _propertiesSubscription;

  @override
  void initState() {
    super.initState();
    _load();
    // Listen to property changes for real-time updates
    _propertiesSubscription = _repo.watchProperties().listen((properties) {
      if (mounted) {
        setState(() {
          _properties = properties;
          _loading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _propertiesSubscription.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await _repo.listProperties();
      setState(() => _properties = data);
    } catch (e) {
      debugPrint('Failed to load properties: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('AI Inspection Workspace')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          SectionHeader(
            title: 'Properties',
            subtitle: 'Detect defects, quantify risk, and summarize findings',
            actions: [
              GradientButton(label: 'Map View', icon: Icons.location_on, onPressed: () => context.push('/map')),
              const SizedBox(width: 8),
              GradientButton(label: 'Add Property', icon: Icons.add, onPressed: () => context.push('/add')),
              const SizedBox(width: 8),
              GradientButton(label: 'Workspace', icon: Icons.auto_awesome, onPressed: () => context.push('/workspace')),
              const SizedBox(width: 8),
              GradientButton(label: 'Insights', icon: Icons.auto_graph, onPressed: () => context.push('/insights')),
            ],
          ),
          const SizedBox(height: 16),
          _Filters(
            onQuery: (q) => setState(() => _query = q),
            onRiskFilter: (f) => setState(() => _riskFilter = f),
            onTagsChanged: (s) => setState(() => _tagFilters = s),
            onSortChanged: (s) => setState(() => _sort = s),
            sortValue: _sort,
          ),
          const SizedBox(height: 8),
          Row(children: [
            ElevatedButton.icon(
              onPressed: _openNaturalLanguageSearch,
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('Ask in natural language'),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _openSemanticSearch,
              icon: const Icon(Icons.travel_explore),
              label: const Text('Semantic search'),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Voice coming soon. Connect a backend for speech-to-text later in Firebase/Supabase panel.',
              child: ElevatedButton.icon(onPressed: null, icon: const Icon(Icons.mic_none), label: const Text('Voice')),
            ),
          ]),
          const SizedBox(height: 16),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 1, childAspectRatio: 2.6, crossAxisSpacing: 16, mainAxisSpacing: 16),
                    itemCount: _filtered().length,
                    itemBuilder: (context, i) => PropertyCard(property: _filtered()[i]),
                  ),
          ),
        ]),
      ),
      floatingActionButton: GradientButton(label: 'Dataset', icon: Icons.table_view, onPressed: () => context.push('/dataset')),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  List<PropertyModel> _filtered() {
    List<PropertyModel> list = _properties.where((p) {
      final matchesQ = _query.isEmpty || p.name.toString().toLowerCase().contains(_query.toLowerCase()) || p.address.toString().toLowerCase().contains(_query.toLowerCase());
      final s = p.riskScore;
      bool matchesF;
      if (_minRisk != null || _maxRisk != null) {
        final min = _minRisk ?? 0;
        final max = _maxRisk ?? 100;
        matchesF = s >= min && s <= max;
      } else {
        matchesF = _riskFilter == 'all' || (_riskFilter == 'low' && s < 33) || (_riskFilter == 'medium' && s >= 33 && s < 66) || (_riskFilter == 'high' && s >= 66);
      }
      final tagSet = p.rooms
          .expand((RoomModel r) => r.findings)
          .expand((FindingModel f) => f.tags)
          .toSet();
      final matchesTags = _tagFilters.isEmpty || _tagFilters.any((t) => tagSet.contains(t));
      return matchesQ && matchesF && matchesTags;
    }).toList();
    switch (_sort) {
      case 'risk_desc':
        list.sort((a, b) => b.riskScore.compareTo(a.riskScore));
        break;
      case 'risk_asc':
        list.sort((a, b) => a.riskScore.compareTo(b.riskScore));
        break;
      case 'name':
        list.sort((a, b) => a.name.toString().compareTo(b.name.toString()));
        break;
      case 'recent':
      default:
        list.sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    }
    return list;
  }
}

extension on _DashboardPageState {
  Future<void> _openNaturalLanguageSearch() async {
    final ctrl = TextEditingController(text: _query);
    bool running = false;
    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setM) {
        return AlertDialog(
          title: const Text('Ask your data'),
          content: SizedBox(
            width: 520,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'e.g., Show me high-risk electrical issues in Oakland')),
              const SizedBox(height: 8),
              if (running) const LinearProgressIndicator(minHeight: 2),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
            TextButton(
              onPressed: running
                  ? null
                  : () async {
                      setM(() => running = true);
                      try {
                        final f = await _ai.parseSearchQuery(ctrl.text);
                        if (!mounted) return;
                        setState(() {
                          _query = f.city?.isNotEmpty == true ? f.city! : '';
                          _tagFilters = f.tags.toSet();
                          _minRisk = f.minRisk;
                          _maxRisk = f.maxRisk;
                          _riskFilter = 'all';
                        });
                      } catch (e) {
                        debugPrint('NL search failed: $e');
                      } finally {
                        if (context.mounted) Navigator.of(context).pop();
                      }
                    },
              child: const Text('Apply'),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _openSemanticSearch() async {
    final ctrl = TextEditingController(text: _query);
    List<SearchHit> hits = const [];
    bool running = false;
    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setM) {
        return AlertDialog(
          title: const Text('Semantic search'),
          content: SizedBox(
            width: 560,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'e.g., electrical issues near kitchen damp')),
              const SizedBox(height: 8),
              if (running) const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: 8),
              if (hits.isNotEmpty)
                SizedBox(
                  height: 300,
                  child: ListView.builder(
                    itemCount: hits.length,
                    itemBuilder: (context, i) {
                      final h = hits[i];
                      return ListTile(
                        leading: CircleAvatar(radius: 12, child: Text(((h.score * 100).toInt()).toString())),
                        title: Text(h.title),
                        subtitle: Text('${h.propertyName} • ${h.roomName} • ${h.tags.map((e) => e.name).join(', ')}'),
                        onTap: () {
                          Navigator.of(context).pop();
                          context.push('/property/${h.propertyId}/room/${h.roomId}');
                        },
                      );
                    },
                  ),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
            TextButton(
              onPressed: running
                  ? null
                  : () async {
                      setM(() => running = true);
                      try {
                        final engine = SemanticSearch();
                        hits = engine.search(ctrl.text, _properties);
                      } catch (e) {
                        debugPrint('semantic search failed: $e');
                      } finally {
                        setM(() => running = false);
                      }
                    },
              child: const Text('Search'),
            ),
          ],
        );
      }),
    );
  }
}

class _Filters extends StatelessWidget {
  final ValueChanged<String> onQuery;
  final ValueChanged<String> onRiskFilter;
  final ValueChanged<Set<DefectTag>> onTagsChanged; // Set<DefectTag>
  final ValueChanged<String> onSortChanged;
  final String sortValue;
  const _Filters({required this.onQuery, required this.onRiskFilter, required this.onTagsChanged, required this.onSortChanged, required this.sortValue});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search address or name', border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
            onChanged: onQuery,
          ),
        ),
        const SizedBox(width: 12),
        DropdownButton<String>(
          value: sortValue,
          items: const [
            DropdownMenuItem(value: 'recent', child: Text('Recent')),
            DropdownMenuItem(value: 'risk_desc', child: Text('Risk: High→Low')),
            DropdownMenuItem(value: 'risk_asc', child: Text('Risk: Low→High')),
            DropdownMenuItem(value: 'name', child: Text('Name A→Z')),
          ],
          onChanged: (v) => onSortChanged(v ?? 'recent'),
        ),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Wrap(spacing: 8, children: [
          _Chip(label: 'All', selected: true, onSelected: () => onRiskFilter('all')),
          _Chip(label: 'Low', onSelected: () => onRiskFilter('low')),
          _Chip(label: 'Medium', onSelected: () => onRiskFilter('medium')),
          _Chip(label: 'High', onSelected: () => onRiskFilter('high')),
        ]),
      ]),
      const SizedBox(height: 8),
      _TagFilter(onChanged: onTagsChanged),
    ]);
  }
}

class _Chip extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;
  const _Chip({required this.label, this.selected = false, required this.onSelected});

  @override
  State<_Chip> createState() => _ChipState();
}

class _ChipState extends State<_Chip> {
  bool _isSelected = false;
  @override
  void initState() {
    super.initState();
    _isSelected = widget.selected;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _isSelected;
    final color = selected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant;
    return GestureDetector(
      onTap: () => widget.onSelected(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
        child: Text(widget.label, style: Theme.of(context).textTheme.labelMedium!.withColor(color)),
      ),
    );
  }
}

class _TagFilter extends StatefulWidget {
  final ValueChanged<Set<DefectTag>> onChanged;
  const _TagFilter({required this.onChanged});

  @override
  State<_TagFilter> createState() => _TagFilterState();
}

class _TagFilterState extends State<_TagFilter> {
  final Set<DefectTag> _selected = {};
  @override
  Widget build(BuildContext context) {
    final tags = DefectTag.values;
    return Wrap(spacing: 8, children: [
      for (final t in tags)
        FilterChip(
          label: Text(t.name[0].toUpperCase() + t.name.substring(1)),
          selected: _selected.contains(t),
          onSelected: (sel) {
            setState(() {
              if (sel) {
                _selected.add(t);
              } else {
                _selected.remove(t);
              }
            });
            widget.onChanged({..._selected});
          },
        ),
    ]);
  }
}
