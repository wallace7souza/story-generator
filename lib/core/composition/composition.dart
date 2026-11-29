import 'dart:math' as math;

import '../models/canvas_settings.dart';
import '../models/enums.dart';
import '../models/image_item.dart';
import '../models/overlay_item.dart';

/// Retângulo em pixels do canvas (origem no canto superior esquerdo).
class LayerRect {
  const LayerRect(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;
  double get centerX => left + width / 2;
  double get centerY => top + height / 2;

  /// Versão com coordenadas inteiras e dimensões pares, como o FFmpeg exige
  /// para yuv420p.
  LayerRect toEvenPixels() {
    int even(double v) => math.max(2, (v / 2).round() * 2);
    final w = even(width);
    final h = even(height);
    return LayerRect(
      (centerX - w / 2).roundToDouble(),
      (centerY - h / 2).roundToDouble(),
      w.toDouble(),
      h.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LayerRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() =>
      'LayerRect(${left.toStringAsFixed(1)}, ${top.toStringAsFixed(1)}, '
      '${width.toStringAsFixed(1)} × ${height.toStringAsFixed(1)})';
}

/// Geometria da composição, compartilhada entre o preview (Flutter) e o
/// render (FFmpeg). Nunca distorce a proporção da imagem.
abstract final class Composition {
  /// Escala base do modo de ajuste, antes do zoom.
  static double baseScale({
    required FitMode mode,
    required double canvasWidth,
    required double canvasHeight,
    required double sourceWidth,
    required double sourceHeight,
  }) {
    final sx = canvasWidth / sourceWidth;
    final sy = canvasHeight / sourceHeight;
    return switch (mode) {
      FitMode.cover => math.max(sx, sy),
      FitMode.contain => math.min(sx, sy),
      FitMode.custom => 1.0,
    };
  }

  /// Retângulo da imagem no canvas: escala base × zoom, centralizada e
  /// deslocada por (offsetX, offsetY).
  static LayerRect imageRect({
    required CanvasSettings canvas,
    required ImageItem image,
    required double sourceWidth,
    required double sourceHeight,
  }) {
    final cw = canvas.width.toDouble();
    final ch = canvas.height.toDouble();
    final scale =
        baseScale(
          mode: image.fitMode,
          canvasWidth: cw,
          canvasHeight: ch,
          sourceWidth: sourceWidth,
          sourceHeight: sourceHeight,
        ) *
        image.zoom;
    final w = sourceWidth * scale;
    final h = sourceHeight * scale;
    return LayerRect(
      cw / 2 + image.offsetX - w / 2,
      ch / 2 + image.offsetY - h / 2,
      w,
      h,
    );
  }

  /// Retângulo do overlay: centro em (x, y), tamanho base × zoom.
  static LayerRect overlayRect(OverlayItem overlay) {
    final w = overlay.width * overlay.zoom;
    final h = overlay.height * overlay.zoom;
    return LayerRect(overlay.x - w / 2, overlay.y - h / 2, w, h);
  }

  /// Tamanho inicial de um overlay importado: até 40% da largura do canvas,
  /// sem ampliar imagens pequenas, mantendo a proporção.
  static (double, double) initialOverlaySize({
    required CanvasSettings canvas,
    required int sourceWidth,
    required int sourceHeight,
  }) {
    final maxW = canvas.width * 0.4;
    final maxH = canvas.height * 0.4;
    final scale = math.min(
      1.0,
      math.min(maxW / sourceWidth, maxH / sourceHeight),
    );
    return (sourceWidth * scale, sourceHeight * scale);
  }
}
