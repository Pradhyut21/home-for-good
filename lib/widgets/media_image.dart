import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/services/media_store.dart';

/// Renders a MediaItem image supporting both asset paths and in-memory images (memory://id)
class MediaImage extends StatelessWidget {
  final MediaItem media;
  final BoxFit fit;
  final double? width;
  final double? height;
  const MediaImage({super.key, required this.media, this.fit = BoxFit.cover, this.width, this.height});

  @override
  Widget build(BuildContext context) {
    final memId = MemoryMediaStore.idFromMemoryPath(media.path);
    if (memId != null) {
      final bytes = MemoryMediaStore().get(memId);
      if (bytes != null) {
        return Image.memory(bytes, fit: fit, width: width, height: height);
      }
    }
    // Fallback to asset
    return Image.asset(media.path, fit: fit, width: width, height: height);
  }
}
