import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// One finger-drawn stroke on the note drawing canvas.
class DrawingStroke {
  final List<Offset> points;
  final Color color;
  final double width;

  /// Eraser strokes paint in the canvas background colour.
  final bool isEraser;

  const DrawingStroke({
    required this.points,
    required this.color,
    required this.width,
    this.isEraser = false,
  });
}

const drawingBackground = Colors.white;

/// Renders [strokes] (drawn in a [size] canvas) to PNG bytes at
/// [scale]x resolution so the saved image stays sharp in the viewer.
Future<Uint8List> renderDrawingPng(
  List<DrawingStroke> strokes,
  Size size, {
  double scale = 2.0,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(scale);
  paintDrawing(canvas, strokes, size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (size.width * scale).round(),
    (size.height * scale).round(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) throw Exception('畫圖匯出失敗');
  return data.buffer.asUint8List();
}

/// Shared painting for the on-screen canvas and the PNG export, so what
/// Aaron sees is exactly what gets saved.
void paintDrawing(Canvas canvas, List<DrawingStroke> strokes, Size size) {
  canvas.drawRect(Offset.zero & size, Paint()..color = drawingBackground);
  for (final stroke in strokes) {
    if (stroke.points.isEmpty) continue;
    final paint = Paint()
      ..color = stroke.isEraser ? drawingBackground : stroke.color
      ..strokeWidth = stroke.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (stroke.points.length == 1) {
      canvas.drawCircle(
        stroke.points.first,
        stroke.width / 2,
        Paint()..color = paint.color,
      );
      continue;
    }
    final path = Path()..moveTo(stroke.points.first.dx, stroke.points.first.dy);
    for (final point in stroke.points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, paint);
  }
}

class _DrawingPainter extends CustomPainter {
  final List<DrawingStroke> strokes;
  const _DrawingPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) => paintDrawing(canvas, strokes, size);

  @override
  bool shouldRepaint(_DrawingPainter oldDelegate) =>
      !identical(oldDelegate.strokes, strokes);
}

/// Full-screen handwriting/drawing canvas for notes.
///
/// Returns the drawing as PNG bytes on 確定， or null on cancel.
/// The caller stores the bytes with the note's other images.
class NoteDrawingPage extends StatefulWidget {
  const NoteDrawingPage({super.key});

  @override
  State<NoteDrawingPage> createState() => _NoteDrawingPageState();
}

class _NoteDrawingPageState extends State<NoteDrawingPage> {
  static const _colors = <Color>[
    Colors.black,
    Colors.red,
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.purple,
  ];
  static const _widths = <double>[2, 4, 8, 14];

  final List<DrawingStroke> _strokes = [];
  final List<DrawingStroke> _redoStack = [];
  DrawingStroke? _current;
  Color _color = Colors.black;
  double _width = 4;
  bool _eraser = false;
  bool _saving = false;
  Size _canvasSize = Size.zero;

  void _startStroke(Offset position) {
    _redoStack.clear();
    setState(() {
      _current = DrawingStroke(
        points: [position],
        color: _color,
        width: _eraser ? _width * 3 : _width,
        isEraser: _eraser,
      );
    });
  }

  void _extendStroke(Offset position) {
    final current = _current;
    if (current == null) return;
    setState(() {
      _current = DrawingStroke(
        points: [...current.points, position],
        color: current.color,
        width: current.width,
        isEraser: current.isEraser,
      );
    });
  }

  void _endStroke() {
    final current = _current;
    if (current == null) return;
    setState(() {
      _strokes.add(current);
      _current = null;
    });
  }

  void _undo() {
    if (_strokes.isEmpty) return;
    setState(() => _redoStack.add(_strokes.removeLast()));
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    setState(() => _strokes.add(_redoStack.removeLast()));
  }

  Future<void> _clear() async {
    if (_strokes.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除畫布'),
        content: const Text('確定要清除晒所有筆劃嗎？清除後可以用復原拎返。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // Clear is undoable: park every stroke on the redo stack in order.
    setState(() {
      _redoStack
        ..clear()
        ..addAll(_strokes.reversed);
      _strokes.clear();
    });
  }

  Future<void> _confirm() async {
    if (_strokes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請先畫啲嘢，先至確定')),
      );
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final bytes = await renderDrawingPng(_strokes, _canvasSize);
      if (mounted) Navigator.of(context).pop(bytes);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('儲存畫圖失敗：$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = [..._strokes, if (_current != null) _current!];
    return Scaffold(
      appBar: AppBar(
        title: const Text('手寫畫圖'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: '取消',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: '復原',
            onPressed: _strokes.isEmpty ? null : _undo,
          ),
          IconButton(
            icon: const Icon(Icons.redo),
            tooltip: '重做',
            onPressed: _redoStack.isEmpty ? null : _redo,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: '清除',
            onPressed: _strokes.isEmpty ? null : _clear,
          ),
          TextButton.icon(
            onPressed: _saving ? null : _confirm,
            icon: const Icon(Icons.check),
            label: const Text('確定'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                _canvasSize = constraints.biggest;
                return GestureDetector(
                  onPanStart: (d) => _startStroke(d.localPosition),
                  onPanUpdate: (d) => _extendStroke(d.localPosition),
                  onPanEnd: (_) => _endStroke(),
                  onPanCancel: _endStroke,
                  child: CustomPaint(
                    painter: _DrawingPainter(visible),
                    size: Size.infinite,
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final color in _colors)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _color = color;
                              _eraser = false;
                            }),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: !_eraser && _color == color
                                      ? Theme.of(context).colorScheme.primary
                                      : Colors.grey.shade400,
                                  width: !_eraser && _color == color ? 3 : 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        icon: const Icon(Icons.cleaning_services_outlined),
                        tooltip: '擦膠',
                        isSelected: _eraser,
                        onPressed: () => setState(() => _eraser = !_eraser),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('粗幼'),
                      for (final width in _widths)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Container(
                              width: 24,
                              height: width,
                              decoration: BoxDecoration(
                                color: _eraser ? Colors.grey : _color,
                                borderRadius: BorderRadius.circular(width),
                              ),
                            ),
                            selected: _width == width,
                            onSelected: (_) =>
                                setState(() => _width = width),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
