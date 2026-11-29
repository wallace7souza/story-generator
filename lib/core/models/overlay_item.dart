import '../utils/json_utils.dart';

/// Imagem sobreposta à composição durante um intervalo da timeline global.
class OverlayItem {
  const OverlayItem({
    required this.id,
    required this.path,
    required this.width,
    required this.height,
    this.name = '',
    this.x = 540,
    this.y = 960,
    this.zoom = 1.0,
    this.opacity = 1.0,
    this.startMs = 0,
    this.endMs,
  });

  final String id;

  /// Caminho relativo à pasta do projeto, sempre com `/`.
  final String path;

  /// Nome amigável exibido nas listas.
  final String name;

  /// Tamanho base em pixels do canvas (antes do [zoom]).
  final double width;
  final double height;

  /// Centro do overlay em pixels do canvas.
  final double x;
  final double y;

  final double zoom;

  /// 0 (transparente) a 1 (opaco).
  final double opacity;

  /// Início na timeline global.
  final int startMs;

  /// Fim na timeline global; `null` significa até o final do vídeo.
  final int? endMs;

  /// Fim efetivo, dado o total da timeline.
  int effectiveEndMs(int totalMs) => endMs ?? totalMs;

  /// Visível no instante [ms]? Intervalo semiaberto `[início, fim)`.
  bool isVisibleAt(int ms, int totalMs) =>
      ms >= startMs && ms < effectiveEndMs(totalMs);

  OverlayItem copyWith({
    String? path,
    String? name,
    double? width,
    double? height,
    double? x,
    double? y,
    double? zoom,
    double? opacity,
    int? startMs,
    int? Function()? endMs,
  }) => OverlayItem(
    id: id,
    path: path ?? this.path,
    name: name ?? this.name,
    width: width ?? this.width,
    height: height ?? this.height,
    x: x ?? this.x,
    y: y ?? this.y,
    zoom: zoom ?? this.zoom,
    opacity: opacity ?? this.opacity,
    startMs: startMs ?? this.startMs,
    endMs: endMs != null ? endMs() : this.endMs,
  );

  JsonMap toJson() => {
    'id': id,
    'path': path,
    'name': name,
    'width': width,
    'height': height,
    'x': x,
    'y': y,
    'zoom': zoom,
    'opacity': opacity,
    'startMs': startMs,
    'endMs': endMs,
  };

  factory OverlayItem.fromJson(JsonMap json) => OverlayItem(
    id: readString(json, 'id'),
    path: readString(json, 'path'),
    name: readString(json, 'name'),
    width: readDouble(json, 'width', 300),
    height: readDouble(json, 'height', 300),
    x: readDouble(json, 'x', 540),
    y: readDouble(json, 'y', 960),
    zoom: readDouble(json, 'zoom', 1).clamp(0.05, 20),
    opacity: readDouble(json, 'opacity', 1).clamp(0, 1),
    startMs: readInt(json, 'startMs').clamp(0, maxDurationMs),
    endMs: readIntOrNull(json, 'endMs'),
  );
}
