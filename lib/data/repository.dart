import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/data/sample_data.dart';

/// Simple repository abstraction. Later replace impl to fetch from backend.
abstract class InspectionRepository {
  Future<List<PropertyModel>> listProperties();
  Future<PropertyModel?> getProperty(String id);
  Stream<List<PropertyModel>> watchProperties();

  // Mutations
  Future<PropertyModel> createProperty({required String name, required String address, double? lat, double? lng, String? image});
  Future<PropertyModel?> updateProperty(PropertyModel property);
  Future<RoomModel?> addRoom({required String propertyId, required String name});
  Future<void> reorderRooms({required String propertyId, required int oldIndex, required int newIndex});
  Future<FindingModel?> addFinding({required String propertyId, required String roomId, required FindingModel finding});
  Future<CommentModel?> addComment({required String propertyId, required String roomId, required String findingId, required CommentModel comment});
  Future<TaskModel?> addTask({required String propertyId, required String roomId, required String findingId, required TaskModel task});
  Future<TaskModel?> toggleTaskStatus({required String propertyId, required String roomId, required String findingId, required String taskId});
    Future<MediaItem?> updateMediaMetadata({required String propertyId, required String roomId, required String findingId, required String mediaId, required Map<String, dynamic> metadata});
}

class InMemoryInspectionRepository implements InspectionRepository {
  // Singleton to persist in-memory state across pages
  static final InMemoryInspectionRepository _instance = InMemoryInspectionRepository._internal();
  factory InMemoryInspectionRepository() => _instance;
  InMemoryInspectionRepository._internal();

  final List<PropertyModel> _properties = SampleData.load();
  final StreamController<List<PropertyModel>> _propsSubject = StreamController<List<PropertyModel>>.broadcast();

  void _emit() {
    // Emit a sorted copy to keep listeners consistent
    final list = [..._properties]..sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    try {
      _propsSubject.add(list);
    } catch (e) {
      debugPrint('emit properties failed: $e');
    }
  }

  @override
  Stream<List<PropertyModel>> watchProperties() => _propsSubject.stream;

  String _genId(String prefix) => '${prefix}_${DateTime.now().millisecondsSinceEpoch}';
  double _score(List<RoomModel> rooms) {
    int points = 0;
    int findings = 0;
    for (final r in rooms) {
      for (final f in r.findings) {
        findings++;
        points += switch (f.severity) { Severity.high => 3, Severity.medium => 2, Severity.low => 1 };
      }
    }
    if (findings == 0) return 0;
    final maxPoints = findings * 3;
    return (points / maxPoints) * 100;
  }

  @override
  Future<List<PropertyModel>> listProperties() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final list = [..._properties]..sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    // Proactively emit the current list so subscribers get an initial snapshot
    _emit();
    return list;
  }

  @override
  Future<PropertyModel?> getProperty(String id) async {
    try {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      return _properties.firstWhere((p) => p.id == id);
    } catch (e) {
      debugPrint('getProperty failed: $e');
      return null;
    }
  }

  @override
  Future<PropertyModel> createProperty({required String name, required String address, double? lat, double? lng, String? image}) async {
    final newProp = PropertyModel(
      id: _genId('p'),
      name: name,
      address: address,
      lat: lat,
      lng: lng,
      image: image,
      rooms: const [],
      riskScore: 0,
      lastUpdated: DateTime.now(),
    );
    _properties.insert(0, newProp);
    _emit();
    return newProp;
  }

  @override
  Future<PropertyModel?> updateProperty(PropertyModel property) async {
    final idx = _properties.indexWhere((p) => p.id == property.id);
    if (idx == -1) return null;
    _properties[idx] = property.copyWith(lastUpdated: DateTime.now());
    _emit();
    return _properties[idx];
  }

  @override
  Future<RoomModel?> addRoom({required String propertyId, required String name}) async {
    final idx = _properties.indexWhere((p) => p.id == propertyId);
    if (idx == -1) return null;
    final newRoom = RoomModel(id: _genId('r'), name: name, findings: const []);
    final rooms = [..._properties[idx].rooms, newRoom];
    final updated = _properties[idx].copyWith(rooms: rooms, riskScore: _score(rooms), lastUpdated: DateTime.now());
    _properties[idx] = updated;
    _emit();
    return newRoom;
  }

  @override
  Future<void> reorderRooms({required String propertyId, required int oldIndex, required int newIndex}) async {
    final idx = _properties.indexWhere((p) => p.id == propertyId);
    if (idx == -1) return;
    final rooms = [..._properties[idx].rooms];
    final item = rooms.removeAt(oldIndex);
    rooms.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, item);
    final updated = _properties[idx].copyWith(rooms: rooms, lastUpdated: DateTime.now());
    _properties[idx] = updated;
    _emit();
  }

  @override
  Future<FindingModel?> addFinding({required String propertyId, required String roomId, required FindingModel finding}) async {
    final pIdx = _properties.indexWhere((p) => p.id == propertyId);
    if (pIdx == -1) return null;
    final rooms = _properties[pIdx].rooms.map((r) {
      if (r.id != roomId) return r;
      final findings = [...r.findings, finding];
      return RoomModel(id: r.id, name: r.name, findings: findings);
    }).toList();
    final updated = _properties[pIdx].copyWith(rooms: rooms, riskScore: _score(rooms), lastUpdated: DateTime.now());
    _properties[pIdx] = updated;
    _emit();
    return finding;
  }

  @override
  Future<CommentModel?> addComment({required String propertyId, required String roomId, required String findingId, required CommentModel comment}) async {
    final pIdx = _properties.indexWhere((p) => p.id == propertyId);
    if (pIdx == -1) return null;
    final rooms = _properties[pIdx].rooms.map((r) {
      if (r.id != roomId) return r;
      final findings = r.findings.map((f) {
        if (f.id != findingId) return f;
        final updated = FindingModel(
          id: f.id,
          title: f.title,
          notes: f.notes,
          tags: f.tags,
          severity: f.severity,
          media: f.media,
          comments: [...f.comments, comment],
          tasks: f.tasks,
        );
        return updated;
      }).toList();
      return RoomModel(id: r.id, name: r.name, findings: findings);
    }).toList();
    final updated = _properties[pIdx].copyWith(rooms: rooms, lastUpdated: DateTime.now());
    _properties[pIdx] = updated;
    _emit();
    return comment;
  }

  @override
  Future<TaskModel?> addTask({required String propertyId, required String roomId, required String findingId, required TaskModel task}) async {
    final pIdx = _properties.indexWhere((p) => p.id == propertyId);
    if (pIdx == -1) return null;
    final rooms = _properties[pIdx].rooms.map((r) {
      if (r.id != roomId) return r;
      final findings = r.findings.map((f) {
        if (f.id != findingId) return f;
        final updated = FindingModel(
          id: f.id,
          title: f.title,
          notes: f.notes,
          tags: f.tags,
          severity: f.severity,
          media: f.media,
          comments: f.comments,
          tasks: [...f.tasks, task],
        );
        return updated;
      }).toList();
      return RoomModel(id: r.id, name: r.name, findings: findings);
    }).toList();
    final updated = _properties[pIdx].copyWith(rooms: rooms, lastUpdated: DateTime.now());
    _properties[pIdx] = updated;
    _emit();
    return task;
  }

  @override
  Future<TaskModel?> toggleTaskStatus({required String propertyId, required String roomId, required String findingId, required String taskId}) async {
    final pIdx = _properties.indexWhere((p) => p.id == propertyId);
    if (pIdx == -1) return null;
    TaskModel? result;
    final rooms = _properties[pIdx].rooms.map((r) {
      if (r.id != roomId) return r;
      final findings = r.findings.map((f) {
        if (f.id != findingId) return f;
        final tasks = f.tasks.map((t) {
          if (t.id != taskId) return t;
          final next = t.status == TaskStatus.open ? TaskStatus.done : TaskStatus.open;
          result = t.copyWith(status: next);
          return t.copyWith(status: next);
        }).toList();
        return FindingModel(
          id: f.id,
          title: f.title,
          notes: f.notes,
          tags: f.tags,
          severity: f.severity,
          media: f.media,
          comments: f.comments,
          tasks: tasks,
        );
      }).toList();
      return RoomModel(id: r.id, name: r.name, findings: findings);
    }).toList();
    final updated = _properties[pIdx].copyWith(rooms: rooms, lastUpdated: DateTime.now());
    _properties[pIdx] = updated;
    _emit();
    return result;
  }

  @override
  Future<MediaItem?> updateMediaMetadata({required String propertyId, required String roomId, required String findingId, required String mediaId, required Map<String, dynamic> metadata}) async {
    final pIdx = _properties.indexWhere((p) => p.id == propertyId);
    if (pIdx == -1) return null;
    MediaItem? updatedMedia;
    final rooms = _properties[pIdx].rooms.map((r) {
      if (r.id != roomId) return r;
      final findings = r.findings.map((f) {
        if (f.id != findingId) return f;
        final medias = f.media.map((m) {
          if (m.id != mediaId) return m;
          updatedMedia = MediaItem(id: m.id, path: m.path, type: m.type, metadata: {...(m.metadata ?? {}), ...metadata});
          return updatedMedia!;
        }).toList();
        return FindingModel(
          id: f.id,
          title: f.title,
          notes: f.notes,
          tags: f.tags,
          severity: f.severity,
          media: medias,
          comments: f.comments,
          tasks: f.tasks,
        );
      }).toList();
      return RoomModel(id: r.id, name: r.name, findings: findings);
    }).toList();
    final updated = _properties[pIdx].copyWith(rooms: rooms, lastUpdated: DateTime.now());
    _properties[pIdx] = updated;
    _emit();
    return updatedMedia;
  }
}
