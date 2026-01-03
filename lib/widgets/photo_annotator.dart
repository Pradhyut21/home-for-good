import 'dart:ui' as ui;
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// A simple freehand photo annotation overlay.
/// Supports pen colors, stroke width, undo, and clear. Returns annotations as
/// normalized strokes: [{color: 0xFF000000, width: 4.0, points: [{x:0.1,y:0.2}, ...]}]
class PhotoAnnotator extends StatefulWidget {
  final ImageProvider imageProvider;
  final List<Map<String, dynamic>> initialAnnotations;
  const PhotoAnnotator({super.key, required this.imageProvider, this.initialAnnotations = const []});

  @override
  State<PhotoAnnotator> createState() => _PhotoAnnotatorState();
}

class _PhotoAnnotatorState extends State<PhotoAnnotator> {
  final List<_Stroke> _strokes = [];
  Color _color = Colors.red;
  double _width = 4.0;

  @override
  void initState() {
    super.initState();
    for (final m in widget.initialAnnotations) {
      final pts = <Offset>[];
      final lp = m['points'] as List<dynamic>?;
      if (lp != null) {
        for (final p in lp) {
          pts.add(Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()));
        }
      }
      _strokes.add(_Stroke(Color((m['color'] as int?) ?? Colors.red.value), (m['width'] as num?)?.toDouble() ?? 4.0, pts));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Annotate'),
        actions: [
          IconButton(icon: const Icon(Icons.undo), tooltip: 'Undo', onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast())),
          IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Clear', onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.clear())),
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).pop(_serialize());
            },
            icon: const Icon(Icons.check),
            label: const Text('Done'),
          ),
        ],
      ),
      body: LayoutBuilder(builder: (context, c) {
        return Stack(children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4,
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: c.maxWidth,
                  height: c.maxHeight,
                  child: _PaintSurface(
                    imageProvider: widget.imageProvider,
                    strokes: _strokes,
                    onAddPoint: (pt) => setState(() => _addPoint(pt, c.biggest)),
                    onStartStroke: () => setState(() => _strokes.add(_Stroke(_color, _width, []))),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: _Toolbar(
              color: _color,
              width: _width,
              onColor: (c) => setState(() => _color = c),
              onWidth: (w) => setState(() => _width = w),
            ),
          )
        ]);
      }),
    );
  }

  void _addPoint(Offset p, Size canvasSize) {
    if (_strokes.isEmpty) return;
    // Normalize to 0..1
    final nx = (p.dx / canvasSize.width).clamp(0.0, 1.0);
    final ny = (p.dy / canvasSize.height).clamp(0.0, 1.0);
    _strokes.last.points.add(Offset(nx, ny));
  }

  List<Map<String, dynamic>> _serialize() => _strokes
      .where((s) => s.points.length > 1)
      .map((s) => {
            'color': s.color.value,
            'width': s.width,
            'points': s.points.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
          })
      .toList();
}

class _Toolbar extends StatelessWidget {
  final Color color;
  final double width;
  final ValueChanged<Color> onColor;
  final ValueChanged<double> onWidth;
  const _Toolbar({required this.color, required this.width, required this.onColor, required this.onWidth});

  @override
  Widget build(BuildContext context) {
    final palette = [Colors.red, Colors.green, Colors.blue, Colors.yellow, Colors.black, Colors.white];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2))),
      child: Row(children: [
        for (final c in palette)
          GestureDetector(
            onTap: () => onColor(c),
            child: Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(shape: BoxShape.circle, color: c, border: Border.all(color: Colors.white, width: color == c ? 3 : 1)),
            ),
          ),
        const SizedBox(width: 8),
        const Icon(Icons.brush),
        Slider(value: width, min: 2, max: 16, onChanged: onWidth),
      ]),
    );
  }
}

class _Stroke {
  final Color color;
  final double width;
  final List<Offset> points;
  _Stroke(this.color, this.width, this.points);
}

class _PaintSurface extends StatefulWidget {
  final ImageProvider imageProvider;
  final List<_Stroke> strokes;
  final ValueChanged<Offset> onAddPoint;
  final VoidCallback onStartStroke;
  const _PaintSurface({required this.imageProvider, required this.strokes, required this.onAddPoint, required this.onStartStroke});

  @override
  State<_PaintSurface> createState() => _PaintSurfaceState();
}

class _PaintSurfaceState extends State<_PaintSurface> {
  ui.Image? _img;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    final stream = widget.imageProvider.resolve(const ImageConfiguration());
    late ImageStreamListener listener;
    final c = Completer<void>();
    listener = ImageStreamListener((info, _) {
      _img = info.image;
      c.complete();
      stream.removeListener(listener);
      if (mounted) setState(() {});
    }, onError: (e, s) {
      c.completeError(e!);
      stream.removeListener(listener);
    });
    stream.addListener(listener);
    await c.future; // ignore result
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (_) => widget.onStartStroke(),
      onPanUpdate: (d) => widget.onAddPoint(d.localPosition),
      child: CustomPaint(
        painter: _AnnotPainter(uiImage: _img, strokes: widget.strokes),
        size: Size.infinite,
      ),
    );
  }
}

class _AnnotPainter extends CustomPainter {
  final ui.Image? uiImage;
  final List<_Stroke> strokes;
  _AnnotPainter({required this.uiImage, required this.strokes});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (uiImage != null) {
      paintImage(canvas: canvas, rect: rect, image: uiImage!, fit: BoxFit.contain);
    }
    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final paint = Paint()
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s.width;
      final path = Path();
      Offset? last;
      for (final p in s.points) {
        final pt = Offset(p.dx * size.width, p.dy * size.height);
        if (last == null) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
        last = pt;
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AnnotPainter oldDelegate) => oldDelegate.uiImage != uiImage || !listEquals(oldDelegate.strokes, strokes);
}
