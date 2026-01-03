import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mapsreimagined/data/repository.dart';
import 'package:mapsreimagined/theme.dart';

class DatasetPage extends StatefulWidget {
  const DatasetPage({super.key});
  @override
  State<DatasetPage> createState() => _DatasetPageState();
}

class _DatasetPageState extends State<DatasetPage> {
  final _repo = InMemoryInspectionRepository();
  bool _loading = true;
  int _properties = 0;
  int _rooms = 0;
  int _findings = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final props = await _repo.listProperties();
    int rooms = 0, findings = 0;
    for (final p in props) {
      rooms += p.rooms.length;
      for (final r in p.rooms) findings += r.findings.length;
    }
    if (!mounted) return;
    setState(() {
      _properties = props.length;
      _rooms = rooms;
      _findings = findings;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dataset'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.pop())),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sample dataset loaded in-memory. Hook this to Snowflake tables later.', style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: 12),
                Wrap(spacing: 12, runSpacing: 12, children: [
                  _Box(label: 'Properties', value: '$_properties'),
                  _Box(label: 'Rooms', value: '$_rooms'),
                  _Box(label: 'Findings', value: '$_findings'),
                ]),
                const SizedBox(height: 16),
                Text('Tip: Use the Assets panel to upload images, and the Supabase panel to set up a backend that talks to Snowflake using an Edge Function.'),
              ]),
            ),
    );
  }
}

class _Box extends StatelessWidget {
  final String label;
  final String value;
  const _Box({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2))),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge!.semiBold),
        Text(label, style: Theme.of(context).textTheme.labelLarge),
      ]),
    );
  }
}
