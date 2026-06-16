import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_state_models.dart';
import 'package:shrinky/features/editor/presentation/providers/edit_session_provider.dart';

enum DragHandle { topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left, center, none }

class InteractiveEditView extends ConsumerStatefulWidget {
  final Uint8List imageBytes;
  final bool isShowingOriginal;
  const InteractiveEditView({
    super.key, 
    required this.imageBytes,
    this.isShowingOriginal = false,
  });

  @override
  ConsumerState<InteractiveEditView> createState() => _InteractiveEditViewState();
}

class _InteractiveEditViewState extends ConsumerState<InteractiveEditView> {
  ui.Image? _uiImage;
  bool _isDragging = false;
  String _lastRatio = 'Free';

  @override
  void initState() {
    super.initState();
    _loadImage(widget.imageBytes);
  }

  @override
  void didUpdateWidget(InteractiveEditView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageBytes != widget.imageBytes) {
      _loadImage(widget.imageBytes);
    }
  }

  Future<void> _loadImage(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    if (mounted) {
      setState(() {
        _uiImage = frame.image;
      });
      Future.microtask(() {
        final editState = ref.read(editorProvider).workingSnapshot?.editState ?? const EditSessionState();
        ref.read(editorProvider.notifier).updateEditState(editState.copyWith(
          imageWidth: frame.image.width,
          imageHeight: frame.image.height,
        ));
      });
    }
  }

  void _enforceRatio(String ratioLabel) {
    if (ratioLabel == 'Free' || _uiImage == null) return;
    
    double? ratio;
    if (ratioLabel == '1:1') {
      ratio = 1.0;
    } else if (ratioLabel == '4:3') {
      ratio = 4/3;
    } else if (ratioLabel == '16:9') {
      ratio = 16/9;
    } else if (ratioLabel == '9:16') {
      ratio = 9/16;
    } else if (ratioLabel == '3:2') {
      ratio = 3/2;
    } else if (ratioLabel == '2:3') {
      ratio = 2/3;
    }

    if (ratio == null) return;

    final editState = ref.read(editorProvider).workingSnapshot?.editState ?? const EditSessionState();
    final currentRect = editState.cropRect;
    final center = currentRect.center;
    double newWidth = currentRect.width;
    double newHeight = newWidth / ratio;

    if (newHeight > 1.0) {
      newHeight = 1.0;
      newWidth = newHeight * ratio;
    }

    double left = max(0.0, center.dx - newWidth / 2);
    double top = max(0.0, center.dy - newHeight / 2);

    if (left + newWidth > 1.0) {
      left = 1.0 - newWidth;
    }
    if (top + newHeight > 1.0) {
      top = 1.0 - newHeight;
    }

    Future.microtask(() {
      ref.read(editorProvider.notifier).updateEditState(
        editState.copyWith(cropRect: Rect.fromLTWH(left, top, newWidth, newHeight))
      );
    });
  }

  void _handlePanUpdate(DragUpdateDetails details, double w, double h, DragHandle handle) {
    final dx = details.delta.dx / w;
    final dy = details.delta.dy / h;

    final editState = ref.read(editorProvider).workingSnapshot?.editState ?? const EditSessionState();
    final currentRect = editState.cropRect;
    double left = currentRect.left;
    double top = currentRect.top;
    double right = currentRect.right;
    double bottom = currentRect.bottom;

    switch (handle) {
      case DragHandle.topLeft:
        left += dx; top += dy; break;
      case DragHandle.top:
        top += dy; break;
      case DragHandle.topRight:
        right += dx; top += dy; break;
      case DragHandle.right:
        right += dx; break;
      case DragHandle.bottomRight:
        right += dx; bottom += dy; break;
      case DragHandle.bottom:
        bottom += dy; break;
      case DragHandle.bottomLeft:
        left += dx; bottom += dy; break;
      case DragHandle.left:
        left += dx; break;
      default:
        break;
    }

    const minSize = 0.1;
    if (right - left < minSize) {
      if (dx > 0) {
        right = left + minSize;
      } else {
        left = right - minSize;
      }
    }
    if (bottom - top < minSize) {
      if (dy > 0) {
        bottom = top + minSize;
      } else {
        top = bottom - minSize;
      }
    }

    final controller = ref.read(editTransformProvider);
    final M = controller.value;
    Offset imgTL = MatrixUtils.transformPoint(M, Offset.zero);
    Offset imgBR = MatrixUtils.transformPoint(M, Offset(w, h));
    
    double minLeft = max(0.0, imgTL.dx / w);
    double minTop = max(0.0, imgTL.dy / h);
    double maxRight = min(1.0, imgBR.dx / w);
    double maxBottom = min(1.0, imgBR.dy / h);

    left = left.clamp(minLeft, maxRight);
    top = top.clamp(minTop, maxBottom);
    right = right.clamp(minLeft, maxRight);
    bottom = bottom.clamp(minTop, maxBottom);

    ref.read(editorProvider.notifier).updateEditState(
      editState.copyWith(cropRect: Rect.fromLTRB(left, top, right, bottom))
    );
  }

  List<Widget> _buildCropHandles(double w, double h, Rect cropRect) {
    final rect = Rect.fromLTWH(
      cropRect.left * w, cropRect.top * h, cropRect.width * w, cropRect.height * h
    );
    const hitSize = 40.0;
    
    Widget buildHandle(DragHandle type, double left, double top, double width, double height) {
      return Positioned(
        left: left,
        top: top,
        width: width,
        height: height,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (_) => setState(() { _isDragging = true; }),
          onPanEnd: (_) => setState(() { _isDragging = false; }),
          onPanCancel: () => setState(() { _isDragging = false; }),
          onPanUpdate: (details) => _handlePanUpdate(details, w, h, type),
          child: Container(color: Colors.transparent),
        ),
      );
    }
    
    return [
       buildHandle(DragHandle.top, rect.left + hitSize/2, rect.top - hitSize/2, rect.width - hitSize, hitSize),
       buildHandle(DragHandle.bottom, rect.left + hitSize/2, rect.bottom - hitSize/2, rect.width - hitSize, hitSize),
       buildHandle(DragHandle.left, rect.left - hitSize/2, rect.top + hitSize/2, hitSize, rect.height - hitSize),
       buildHandle(DragHandle.right, rect.right - hitSize/2, rect.top + hitSize/2, hitSize, rect.height - hitSize),
       buildHandle(DragHandle.topLeft, rect.left - hitSize/2, rect.top - hitSize/2, hitSize, hitSize),
       buildHandle(DragHandle.topRight, rect.right - hitSize/2, rect.top - hitSize/2, hitSize, hitSize),
       buildHandle(DragHandle.bottomLeft, rect.left - hitSize/2, rect.bottom - hitSize/2, hitSize, hitSize),
       buildHandle(DragHandle.bottomRight, rect.right - hitSize/2, rect.bottom - hitSize/2, hitSize, hitSize),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (_uiImage == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final editState = ref.watch(editorProvider).workingSnapshot?.editState ?? const EditSessionState();
    final isCropActive = editState.activeSubTool == EditSubTool.crop;
    
    if (editState.activeRatio != _lastRatio) {
      _lastRatio = editState.activeRatio;
      _enforceRatio(_lastRatio);
    }

    return Container(
      color: const Color(0xFF1A1A1A),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: CheckerboardPainter()),
          ),
          Center(
            child: LayoutBuilder(
          builder: (context, constraints) {
            bool isRotated90 = (editState.rotateDegrees % 180) != 0;
            final imgRatio = isRotated90 
                ? _uiImage!.height / _uiImage!.width 
                : _uiImage!.width / _uiImage!.height;
            final layoutWidth = constraints.maxWidth;
            final layoutHeight = constraints.maxHeight;
            final layoutRatio = layoutWidth / layoutHeight;
            
            double w, h;
            if (imgRatio > layoutRatio) {
              w = layoutWidth;
              h = layoutWidth / imgRatio;
            } else {
              h = layoutHeight;
              w = layoutHeight * imgRatio;
            }
            
            Future.microtask(() {
              if (editState.layoutWidth != w || editState.layoutHeight != h) {
                ref.read(editorProvider.notifier).updateEditState(
                  editState.copyWith(layoutWidth: w, layoutHeight: h)
                );
              }
            });

            return SizedBox(
                width: w,
                height: h,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 1. The Interactive Image Viewer
                    Positioned.fill(
                      child: GestureDetector(
                        onDoubleTap: () {
                          final controller = ref.read(editTransformProvider);
                          if (controller.value.getMaxScaleOnAxis() > 1.0) {
                            controller.value = Matrix4.identity();
                          } else {
                            controller.value = Matrix4.diagonal3Values(2.0, 2.0, 1.0);
                          }
                        },
                        child: InteractiveViewer(
                          transformationController: ref.read(editTransformProvider),
                          minScale: 0.1,
                          maxScale: 10.0,
                          boundaryMargin: const EdgeInsets.all(double.infinity),
                          child: widget.isShowingOriginal 
                            ? Container(
                                decoration: BoxDecoration(
                                  boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 12, spreadRadius: 2)],
                                  border: Border.all(color: Colors.white12, width: 0.5),
                                ),
                                child: Image.memory(
                                  widget.imageBytes,
                                  fit: BoxFit.contain,
                                ),
                              )
                            : Transform.scale(
                                scaleX: editState.flipH ? -1.0 : 1.0,
                                scaleY: editState.flipV ? -1.0 : 1.0,
                                alignment: Alignment.center,
                                child: Transform.rotate(
                                  angle: editState.straightenDegrees * pi / 180,
                                  child: RotatedBox(
                                    quarterTurns: (editState.rotateDegrees ~/ 90),
                                      child: Container(
                                        width: isRotated90 ? h : w,
                                        height: isRotated90 ? w : h,
                                        decoration: BoxDecoration(
                                          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 12, spreadRadius: 2)],
                                          border: Border.all(color: Colors.white12, width: 0.5),
                                        ),
                                        child: Image.memory(
                                          widget.imageBytes,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                  ),
                                ),
                              ),
                        ),
                      ),
                    ),

                    // 2. The Crop Overlay
                    if (isCropActive && !widget.isShowingOriginal)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: CropOverlayPainter(
                              cropRect: editState.cropRect,
                              isDragging: _isDragging,
                            ),
                          ),
                        ),
                      ),

                    // 3. The Crop Hit Targets
                    if (isCropActive && !widget.isShowingOriginal)
                      ..._buildCropHandles(w, h, editState.cropRect),
                  ],
                ),
              );
          },
        ),
      ),
        ],
      ),
    );
  }
}

class CropOverlayPainter extends CustomPainter {
  final Rect cropRect;
  final bool isDragging;

  CropOverlayPainter({required this.cropRect, required this.isDragging});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      cropRect.left * size.width,
      cropRect.top * size.height,
      cropRect.width * size.width,
      cropRect.height * size.height,
    );

    final bgPaint = Paint()
      ..color = Colors.black.withAlpha(isDragging ? 100 : 180);
    final bgPath = Path()
      ..addRect(Rect.fromLTWH(-10000, -10000, 20000, 20000)) // Cover the whole screen even if image is smaller
      ..addRect(rect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(bgPath, bgPaint);

    final gridPaint = Paint()
      ..color = Colors.white.withAlpha(isDragging ? 100 : 50)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;

    final wThird = rect.width / 3;
    final hThird = rect.height / 3;

    for (int i = 1; i <= 2; i++) {
      canvas.drawLine(Offset(rect.left + wThird * i, rect.top), Offset(rect.left + wThird * i, rect.bottom), gridPaint);
      canvas.drawLine(Offset(rect.left, rect.top + hThird * i), Offset(rect.right, rect.top + hThird * i), gridPaint);
    }

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRect(rect, borderPaint);

    final handlePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const double length = 20;

    void drawCorner(Offset p1, Offset corner, Offset p2) {
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(corner.dx, corner.dy)
        ..lineTo(p2.dx, p2.dy);
      canvas.drawPath(path, handlePaint);
    }

    drawCorner(Offset(rect.left, rect.top + length), rect.topLeft, Offset(rect.left + length, rect.top));
    drawCorner(Offset(rect.right - length, rect.top), rect.topRight, Offset(rect.right, rect.top + length));
    drawCorner(Offset(rect.left, rect.bottom - length), rect.bottomLeft, Offset(rect.left + length, rect.bottom));
    drawCorner(Offset(rect.right - length, rect.bottom), rect.bottomRight, Offset(rect.right, rect.bottom - length));
    
    void drawEdge(Offset p1, Offset p2) {
      canvas.drawLine(p1, p2, handlePaint);
    }
    
    drawEdge(Offset(rect.center.dx - length/2, rect.top), Offset(rect.center.dx + length/2, rect.top));
    drawEdge(Offset(rect.center.dx - length/2, rect.bottom), Offset(rect.center.dx + length/2, rect.bottom));
    drawEdge(Offset(rect.left, rect.center.dy - length/2), Offset(rect.left, rect.center.dy + length/2));
    drawEdge(Offset(rect.right, rect.center.dy - length/2), Offset(rect.right, rect.center.dy + length/2));
  }

  @override
  bool shouldRepaint(covariant CropOverlayPainter oldDelegate) {
    return oldDelegate.cropRect != cropRect || oldDelegate.isDragging != isDragging;
  }
}

class CheckerboardPainter extends CustomPainter {
  final Color color1 = const Color(0xFF1A1A1A);
  final Color color2 = const Color(0xFF222222);
  final double squareSize = 16.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (double y = 0; y < size.height; y += squareSize) {
      for (double x = 0; x < size.width; x += squareSize) {
        final isEven = ((x / squareSize).floor() + (y / squareSize).floor()) % 2 == 0;
        paint.color = isEven ? color1 : color2;
        canvas.drawRect(Rect.fromLTWH(x, y, squareSize, squareSize), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
