import '../utils/json_utils.dart';
import 'enums.dart';

/// Imagem principal da sequência.
class ImageItem {
  const ImageItem({
    required this.id,
    required this.path,
    this.order = 0,
    this.durationMs = defaultDurationMs,
    this.transition = TransitionType.fade,
    this.transitionDurationMs = defaultTransitionMs,
    this.fitMode = FitMode.cover,
    this.zoom = 1.0,
    this.offsetX = 0,
    this.offsetY = 0,
  });

  static const int defaultDurationMs = 5000;
  static const int defaultTransitionMs = 500;
  static const int minDurationMs = 100;

  final String id;

  /// Caminho relativo à pasta do projeto, sempre com `/`.
  final String path;

  /// Posição na sequência (normalizada ao salvar).
  final int order;

  /// Tempo de exibição, incluindo a transição de entrada.
  final int durationMs;

  /// Como esta imagem entra na sequência (ignorado na primeira imagem).
  final TransitionType transition;
  final int transitionDurationMs;

  final FitMode fitMode;

  /// Multiplicador aplicado sobre a escala base do [fitMode].
  final double zoom;

  /// Deslocamento do centro da imagem em pixels do canvas.
  final double offsetX;
  final double offsetY;

  ImageItem copyWith({
    String? path,
    int? order,
    int? durationMs,
    TransitionType? transition,
    int? transitionDurationMs,
    FitMode? fitMode,
    double? zoom,
    double? offsetX,
    double? offsetY,
  }) => ImageItem(
    id: id,
    path: path ?? this.path,
    order: order ?? this.order,
    durationMs: durationMs ?? this.durationMs,
    transition: transition ?? this.transition,
    transitionDurationMs: transitionDurationMs ?? this.transitionDurationMs,
    fitMode: fitMode ?? this.fitMode,
    zoom: zoom ?? this.zoom,
    offsetX: offsetX ?? this.offsetX,
    offsetY: offsetY ?? this.offsetY,
  );

  JsonMap toJson() => {
    'id': id,
    'path': path,
    'order': order,
    'durationMs': durationMs,
    'transition': transition.id,
    'transitionDurationMs': transitionDurationMs,
    'fitMode': fitMode.id,
    'zoom': zoom,
    'offsetX': offsetX,
    'offsetY': offsetY,
  };

  factory ImageItem.fromJson(JsonMap json) => ImageItem(
    id: readString(json, 'id'),
    path: readString(json, 'path'),
    order: readInt(json, 'order'),
    durationMs: readInt(
      json,
      'durationMs',
      defaultDurationMs,
    ).clamp(minDurationMs, maxDurationMs),
    transition: TransitionType.fromId(readStringOrNull(json, 'transition')),
    transitionDurationMs: readInt(
      json,
      'transitionDurationMs',
      defaultTransitionMs,
    ).clamp(0, maxDurationMs),
    fitMode: FitMode.fromId(readStringOrNull(json, 'fitMode')),
    zoom: readDouble(json, 'zoom', 1).clamp(0.05, 20),
    offsetX: readDouble(json, 'offsetX'),
    offsetY: readDouble(json, 'offsetY'),
  );
}
