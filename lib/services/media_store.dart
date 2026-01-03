import 'dart:typed_data';

/// In-memory store for user-picked media during the session.
/// This avoids persisting to disk and works on web/mobile.
class MemoryMediaStore {
  static final MemoryMediaStore _i = MemoryMediaStore._();
  factory MemoryMediaStore() => _i;
  MemoryMediaStore._();

  final Map<String, Uint8List> _bytes = {};

  String put(Uint8List data) {
    final id = 'mem_${DateTime.now().millisecondsSinceEpoch}_${_bytes.length}';
    _bytes[id] = data;
    return id;
  }

  Uint8List? get(String id) => _bytes[id];

  /// Path format used by MediaItem.path for in-memory content
  static String toMemoryPath(String id) => 'memory://$id';
  static String? idFromMemoryPath(String path) => path.startsWith('memory://') ? path.substring('memory://'.length) : null;
}
