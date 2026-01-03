import 'package:flutter/material.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/services/media_store.dart';

/// Displays a media image with vector annotations overlay (if present in metadata['annotations'])
class AnnotatedMedia extends StatelessWidget {
  final MediaItem media;
  final double? width;
  final double? height;
  final BoxFit fit;
  const AnnotatedMedia({super.key, required this.media, this.width, this.height, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final memId = MemoryMediaStore.idFromMemoryPath(media.path);
    final annotations = (media.metadata?['annotations'] as List?)?.cast<Map<String, dynamic>>();
    final image = memId != null ? Image.memory(MemoryMediaStore().get(memId)!, fit: fit, width: width, height: height) : Image.asset(media.path, fit: fit, width: width, height: height);
    return LayoutBuilder(builder: (context, c) {
      return Stack(children: [
        Positioned.fill(child: image),
        if (annotations != null && annotations.isNotEmpty)
          Positioned.fill(
            child: CustomPaint(
              painter: _AnnotationOverlayPainter(annotations: annotations),
            ),
          ),
      ]);
    });
  }
}

class _AnnotationOverlayPainter extends CustomPainter {
  final List<Map<String, dynamic>> annotations;
  _AnnotationOverlayPainter({required this.annotations});

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in annotations) {
      final colorVal = (s['color'] as int?) ?? Colors.red.value;
      final width = (s['width'] as num?)?.toDouble() ?? 4.0;
      final pts = (s['points'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
      final paint = Paint()
        ..color = Color(colorVal)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width;
      final path = Path();
      Offset? last;
      for (final p in pts) {
        final ox = (p['x'] as num).toDouble() * size.width;
        final oy = (p['y'] as num).toDouble() * size.height;
        final pt = Offset(ox, oy);
        if (last == null) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
        last = pt;
      }
      if (last != null) canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AnnotationOverlayPainter oldDelegate) => oldDelegate.annotations != annotations;
}
