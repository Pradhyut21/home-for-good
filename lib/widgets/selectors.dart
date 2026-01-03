import 'package:flutter/material.dart';
import 'package:mapsreimagined/models/property.dart';

/// Selector for DefectTag values using choice chips
class TagSelector extends StatefulWidget {
  final Set<DefectTag> initial;
  final ValueChanged<Set<DefectTag>> onChanged;
  const TagSelector({super.key, required this.initial, required this.onChanged});

  @override
  State<TagSelector> createState() => _TagSelectorState();
}

class _TagSelectorState extends State<TagSelector> {
  late Set<DefectTag> _selected;
  @override
  void initState() {
    super.initState();
    _selected = {...widget.initial};
  }

  @override
  Widget build(BuildContext context) {
    final tags = DefectTag.values;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final t in tags)
        ChoiceChip(
          label: Text(_label(t)),
          selected: _selected.contains(t),
          onSelected: (sel) {
            setState(() {
              if (sel) {
                _selected.add(t);
              } else {
                _selected.remove(t);
              }
            });
            widget.onChanged(_selected);
          },
        ),
    ]);
  }

  String _label(DefectTag t) => t.name[0].toUpperCase() + t.name.substring(1);
}

/// Segmented control-like selector for Severity
class SeveritySelector extends StatelessWidget {
  final Severity value;
  final ValueChanged<Severity> onChanged;
  const SeveritySelector({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final items = Severity.values;
    return Wrap(spacing: 8, children: [
      for (final s in items)
        ChoiceChip(
          label: Text(s.name[0].toUpperCase() + s.name.substring(1)),
          selected: value == s,
          onSelected: (_) => onChanged(s),
        )
    ]);
  }
}
