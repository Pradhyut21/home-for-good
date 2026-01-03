import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:mapsreimagined/models/property.dart';

/// User roles for authorization; map these to Firebase Custom Claims or Supabase RLS later.
enum UserRole { viewer, inspector, manager, contractor }

extension UserRoleX on UserRole {
  bool get canEdit => this == UserRole.inspector || this == UserRole.manager;
  bool get canAssign => this == UserRole.manager || this == UserRole.contractor;
}

/// Abstract realtime sync service. Will be implemented with Firebase (Firestore)
/// or Supabase (Realtime) after you connect a backend in Dreamflow's panel.
abstract class RealtimeSyncService {
  Stream<List<PropertyModel>> watchProperties();
  Future<void> publishProperty(PropertyModel property);
}

/// No-op in-memory passthrough used until a backend is connected.
class LocalRealtimeSyncService implements RealtimeSyncService {
  final StreamController<List<PropertyModel>> _controller = StreamController<List<PropertyModel>>.broadcast();

  @override
  Stream<List<PropertyModel>> watchProperties() => _controller.stream;

  @override
  Future<void> publishProperty(PropertyModel property) async {
    debugPrint('LocalRealtimeSyncService.publishProperty (noop): ${property.id}');
  }
}
