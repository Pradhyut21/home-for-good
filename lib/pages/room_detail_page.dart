import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mapsreimagined/data/repository.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/services/ai_service.dart';
import 'package:mapsreimagined/openai/openai_config.dart' as openai;
import 'package:mapsreimagined/widgets/defect_chip.dart';
import 'package:mapsreimagined/theme.dart';
import 'package:mapsreimagined/widgets/selectors.dart';
import 'package:mapsreimagined/widgets/media_image.dart';
import 'package:mapsreimagined/widgets/annotated_media.dart';
import 'package:mapsreimagined/widgets/photo_annotator.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:typed_data';
import 'package:mapsreimagined/services/media_store.dart';

class RoomDetailPage extends StatefulWidget {
  final String propertyId;
  final String roomId;
  const RoomDetailPage({super.key, required this.propertyId, required this.roomId});

  @override
  State<RoomDetailPage> createState() => _RoomDetailPageState();
}

class _RoomDetailPageState extends State<RoomDetailPage> {
  final _repo = InMemoryInspectionRepository();
  final _ai = SmartAiService();
  PropertyModel? _property;
  RoomModel? _room;
  bool _loading = true;
  final _commentCtrl = TextEditingController();
  final _taskTitleCtrl = TextEditingController();
  final _taskAssigneeCtrl = TextEditingController();
  DateTime? _taskDue;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final p = await _repo.getProperty(widget.propertyId);
    final r = p?.rooms.firstWhere((r) => r.id == widget.roomId);
    setState(() {
      _property = p;
      _room = r;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_room == null) return const Scaffold(body: Center(child: Text('Room not found')));
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final r = _room!;
    return Scaffold(
      appBar: AppBar(leading: IconButton(icon: const Icon(Icons.arrow_back), color: colors.primary, onPressed: () => context.pop()), title: Text(r.name)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddFinding,
        icon: const Icon(Icons.add),
        label: const Text('Add Finding'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(children: [
          for (final f in r.findings)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: colors.outline.withValues(alpha: 0.2))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: f.severity.color, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(f.title, style: text.titleMedium!.semiBold)),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final t in f.tags) DefectChip(t)]),
                if (f.notes != null) ...[
                  const SizedBox(height: 8),
                  Text(f.notes!, style: text.bodyMedium),
                ],
                if (f.media.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 100,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemBuilder: (context, i) {
                        final m = f.media[i];
                        return GestureDetector(
                          onTap: () async {
                            // Open annotator for existing media
                            final memId = MemoryMediaStore.idFromMemoryPath(m.path);
                            final imageProvider = memId != null ? MemoryImage(MemoryMediaStore().get(memId)!) : AssetImage(m.path) as ImageProvider;
                            final initial = (m.metadata?['annotations'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
                            final result = await Navigator.of(context).push<List<Map<String, dynamic>>>(MaterialPageRoute(
                              builder: (_) => PhotoAnnotator(imageProvider: imageProvider, initialAnnotations: initial),
                              fullscreenDialog: true,
                            ));
                            if (result != null) {
                              await _repo.updateMediaMetadata(propertyId: _property!.id, roomId: r.id, findingId: f.id, mediaId: m.id, metadata: {'annotations': result});
                              await _load();
                            }
                          },
                          child: ClipRRect(borderRadius: BorderRadius.circular(12), child: AnnotatedMedia(media: m, fit: BoxFit.cover, width: 140, height: 100)),
                        );
                      },
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemCount: f.media.length,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                // Insights row (cost + failure probability)
                Row(children: [
                  Icon(Icons.attach_money, color: colors.primary, size: 18),
                  const SizedBox(width: 6),
                  Text('Est. cost ~ \$${f.estimatedCost.toStringAsFixed(0)}', style: text.labelMedium),
                  const SizedBox(width: 12),
                  Icon(Icons.trending_up, color: colors.primary, size: 18),
                  const SizedBox(width: 6),
                  Text('Fail prob ${(f.failureProbability * 100).toStringAsFixed(0)}%', style: text.labelMedium),
                ]),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      final tags = await _ai.classifyFromText('${f.title} ${f.notes ?? ''}');
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Suggested: ${tags.map((e) => e.name).join(', ')}')));
                    },
                    icon: Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary),
                    label: Text('Classify', style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                  ),
                ),
                const SizedBox(height: 8),
                // Tasks section
                Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: colors.surfaceContainerHighest.withValues(alpha: 0.15)),
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.task_alt, color: colors.primary),
                      const SizedBox(width: 6),
                      Text('Tasks', style: text.titleSmall!.semiBold),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () async {
                          _taskTitleCtrl.clear();
                          _taskAssigneeCtrl.clear();
                          _taskDue = null;
                          await showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('New Task'),
                              content: Column(mainAxisSize: MainAxisSize.min, children: [
                                TextField(controller: _taskTitleCtrl, decoration: const InputDecoration(labelText: 'Title')),
                                const SizedBox(height: 8),
                                TextField(controller: _taskAssigneeCtrl, decoration: const InputDecoration(labelText: 'Assignee')),
                                const SizedBox(height: 8),
                                StatefulBuilder(builder: (context, setM) {
                                  return Row(children: [
                                    Expanded(child: Text(_taskDue == null ? 'No due date' : 'Due: ${_taskDue!.toLocal().toString().split(' ').first}')),
                                    TextButton(onPressed: () async {
                                      final now = DateTime.now();
                                      final picked = await showDatePicker(context: context, firstDate: now.subtract(const Duration(days: 1)), lastDate: now.add(const Duration(days: 365)), initialDate: now.add(const Duration(days: 7)));
                                      if (picked != null) setM(() => _taskDue = picked);
                                    }, child: const Text('Pick date')),
                                  ]);
                                }),
                              ]),
                              actions: [
                                TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
                                TextButton(
                                  onPressed: () async {
                                    if (_taskTitleCtrl.text.trim().isEmpty) return;
                                    final t = TaskModel(id: 't_${DateTime.now().millisecondsSinceEpoch}', title: _taskTitleCtrl.text.trim(), assignee: _taskAssigneeCtrl.text.trim().isEmpty ? null : _taskAssigneeCtrl.text.trim(), dueDate: _taskDue, status: TaskStatus.open);
                                    await _repo.addTask(propertyId: _property!.id, roomId: r.id, findingId: f.id, task: t);
                                    if (!mounted) return;
                                    Navigator.of(context).pop();
                                    await _load();
                                  },
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          );
                        },
                        icon: const Icon(Icons.add_task),
                        label: const Text('Add Task'),
                      ),
                    ]),
                    if (f.tasks.isEmpty)
                      Text('No tasks yet.', style: text.labelMedium!.withColor(colors.onSurfaceVariant))
                    else
                      Column(children: [
                        for (final t in f.tasks)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Checkbox(
                              value: t.status == TaskStatus.done,
                              onChanged: (_) async {
                                await _repo.toggleTaskStatus(propertyId: _property!.id, roomId: r.id, findingId: f.id, taskId: t.id);
                                await _load();
                              },
                            ),
                            title: Text(t.title),
                            subtitle: Row(children: [
                              if (t.assignee != null) Text('➡ ${t.assignee!}', style: text.labelSmall),
                              const SizedBox(width: 8),
                              if (t.dueDate != null) Text('Due ${t.dueDate!.toLocal().toString().split(' ').first}', style: text.labelSmall),
                            ]),
                          ),
                      ]),
                  ]),
                ),
                const SizedBox(height: 8),
                // Comments section
                Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: colors.surfaceContainerHighest.withValues(alpha: 0.1)),
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.forum, color: colors.primary),
                      const SizedBox(width: 6),
                      Text('Comments', style: text.titleSmall!.semiBold),
                    ]),
                    const SizedBox(height: 8),
                    if (f.comments.isEmpty)
                      Text('No comments yet.', style: text.labelMedium!.withColor(colors.onSurfaceVariant))
                    else
                      Column(children: [
                        for (final c in f.comments)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.person_outline),
                            title: Text(c.author),
                            subtitle: Text(c.text),
                            trailing: Text(c.createdAt.toLocal().toString().split(' ').first, style: text.labelSmall!.withColor(colors.onSurfaceVariant)),
                          ),
                      ]),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(child: TextField(controller: _commentCtrl, decoration: const InputDecoration(hintText: 'Add a comment'))),
                      IconButton(
                        onPressed: () async {
                          if (_commentCtrl.text.trim().isEmpty) return;
                          final c = CommentModel(id: 'c_${DateTime.now().millisecondsSinceEpoch}', author: 'You', text: _commentCtrl.text.trim(), createdAt: DateTime.now());
                          await _repo.addComment(propertyId: _property!.id, roomId: r.id, findingId: f.id, comment: c);
                          _commentCtrl.clear();
                          await _load();
                        },
                        icon: Icon(Icons.send, color: colors.primary),
                        tooltip: 'Post',
                      )
                    ])
                  ]),
                ),
              ]),
            )
        ]),
      ),
    );
  }

  Future<void> _openAddFinding() async {
    final r = _room!;
    final p = _property!;
    final titleCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final assetCtrl = TextEditingController();
    Severity severity = Severity.medium;
    final tags = <DefectTag>{};
    Uint8List? pickedBytes;
    List<Map<String, dynamic>> annotations = [];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        final insets = MediaQuery.of(context).viewInsets;
        return Padding(
          padding: EdgeInsets.only(bottom: insets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('New Finding', style: Theme.of(context).textTheme.titleLarge!.semiBold),
              const SizedBox(height: 12),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title', prefixIcon: Icon(Icons.report))),
              const SizedBox(height: 8),
              TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Notes', prefixIcon: Icon(Icons.notes)), maxLines: 3),
              const SizedBox(height: 12),
              Text('Severity', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              StatefulBuilder(builder: (context, setM) {
                return SeveritySelector(value: severity, onChanged: (s) => setM(() => severity = s));
              }),
              const SizedBox(height: 12),
              Row(children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                    if (res != null && res.files.single.bytes != null) {
                      pickedBytes = res.files.single.bytes!;
                      assetCtrl.text = '';
                      annotations = [];
                      if (context.mounted) setState(() {});
                    }
                  },
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Upload Photo'),
                ),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: assetCtrl, decoration: const InputDecoration(labelText: '...or asset path', prefixIcon: Icon(Icons.image)))),
                const SizedBox(width: 8),
                if (pickedBytes != null)
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(pickedBytes!, width: 56, height: 56, fit: BoxFit.cover))
                else if (assetCtrl.text.isNotEmpty)
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset(assetCtrl.text, width: 56, height: 56, fit: BoxFit.cover)),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                ElevatedButton.icon(
                  onPressed: (pickedBytes == null && assetCtrl.text.trim().isEmpty)
                      ? null
                      : () async {
                          final provider = pickedBytes != null ? MemoryImage(pickedBytes!) as ImageProvider : AssetImage(assetCtrl.text.trim());
                          final result = await Navigator.of(context).push<List<Map<String, dynamic>>>(MaterialPageRoute(
                            builder: (_) => PhotoAnnotator(imageProvider: provider, initialAnnotations: annotations),
                            fullscreenDialog: true,
                          ));
                          if (result != null) {
                            annotations = result;
                            if (mounted) setState(() {});
                          }
                        },
                  icon: const Icon(Icons.gesture),
                  label: const Text('Annotate Photo'),
                ),
                const SizedBox(width: 8),
                if (annotations.isNotEmpty) Text('${annotations.length} stroke(s) added')
              ]),
              const SizedBox(height: 12),
              Row(children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    final suggestions = await _ai.classifyFromText('${titleCtrl.text} ${notesCtrl.text}');
                    tags
                      ..clear()
                      ..addAll(suggestions);
                    if (mounted) setState(() {});
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Suggested: ${suggestions.map((e) => e.name).join(', ')}')));
                    }
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Suggest Tags'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () async {
                    final analysis = await _ai.analyzeFinding(
                      text: '${titleCtrl.text} ${notesCtrl.text}',
                      imageAssetPath: assetCtrl.text.trim().isEmpty ? null : assetCtrl.text.trim(),
                      imageBytes: pickedBytes,
                    );
                    tags
                      ..clear()
                      ..addAll(analysis.tags);
                    severity = analysis.severity;
                    
                    // Always update title if analysis provides a better one
                    if (analysis.suggestedTitle != null && analysis.suggestedTitle!.isNotEmpty) {
                      final currentTitle = titleCtrl.text.trim();
                      // Update if current is empty, generic, or analysis is more specific
                      if (currentTitle.isEmpty || 
                          currentTitle == 'General observation' || 
                          analysis.suggestedTitle != 'General observation') {
                        titleCtrl.text = analysis.suggestedTitle!;
                      }
                    }
                    
                    // Always update notes if analysis provides them
                    if (analysis.suggestedNotes != null && analysis.suggestedNotes!.isNotEmpty) {
                      final currentNotes = notesCtrl.text.trim();
                      if (currentNotes.isEmpty || analysis.suggestedNotes != currentNotes) {
                        notesCtrl.text = analysis.suggestedNotes!;
                      }
                    }
                    
                    if (mounted) setState(() {});
                    if (context.mounted) {
                      final message = analysis.suggestedNotes?.contains('OpenAI configuration') == true
                          ? '${analysis.tags.map((e) => e.name).join(', ')} • ${analysis.severity.name}\n⚠️ ${analysis.suggestedNotes}'
                          : 'Image analysis: ${analysis.tags.map((e) => e.name).join(', ')} • ${analysis.severity.name}';
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(message),
                        duration: const Duration(seconds: 6),
                      ));
                    }
                  },
                  icon: Icon(!openai.openAiConfigured ? Icons.warning : Icons.image_search, 
                           color: !openai.openAiConfigured ? Theme.of(context).colorScheme.error : null),
                  label: Text(!openai.openAiConfigured ? 'Analyze (Limited)' : 'Analyze Image'),
                  style: !openai.openAiConfigured 
                      ? ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.errorContainer)
                      : null,
                ),
                const SizedBox(width: 12),
                Text('Tags', style: Theme.of(context).textTheme.labelLarge),
              ]),
              const SizedBox(height: 8),
              StatefulBuilder(builder: (context, setM) {
                return TagSelector(
                  initial: tags,
                  onChanged: (s) => setM(() {
                    tags
                      ..clear()
                      ..addAll(s);
                  }),
                );
              }),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a title')));
                      return;
                    }
                    // Build media list based on uploaded or asset selection
                    List<MediaItem> media = const [];
                    if (pickedBytes != null) {
                      final id = MemoryMediaStore().put(pickedBytes!);
                      media = [MediaItem(id: 'm_$id', path: MemoryMediaStore.toMemoryPath(id), type: 'image', metadata: annotations.isEmpty ? null : {'annotations': annotations})];
                    } else if (assetCtrl.text.trim().isNotEmpty) {
                      media = [MediaItem(id: 'm_${DateTime.now().millisecondsSinceEpoch}', path: assetCtrl.text.trim(), type: 'image', metadata: annotations.isEmpty ? null : {'annotations': annotations})];
                    }
                    final finding = FindingModel(
                      id: 'f_${DateTime.now().millisecondsSinceEpoch}',
                      title: titleCtrl.text.trim(),
                      notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                      tags: tags.isEmpty ? const [DefectTag.ok] : tags.toList(),
                      severity: severity,
                      media: media,
                    );
                    await _repo.addFinding(propertyId: p.id, roomId: r.id, finding: finding);
                    if (!mounted) return;
                    Navigator.of(context).pop();
                    await _load();
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('Add Finding'),
                ),
              )
            ]),
          ),
        );
      },
    );
  }
}
