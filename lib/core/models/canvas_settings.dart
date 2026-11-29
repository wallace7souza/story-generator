import '../utils/json_utils.dart';

/// Dimensões e taxa de quadros do vídeo final.
class CanvasSettings {
  const CanvasSettings({this.width = 1080, this.height = 1920, this.fps = 30});

  final int width;
  final int height;
  final int fps;

  double get aspectRatio => width / height;

  CanvasSettings copyWith({int? width, int? height, int? fps}) =>
      CanvasSettings(
        width: width ?? this.width,
        height: height ?? this.height,
        fps: fps ?? this.fps,
      );

  JsonMap toJson() => {'width': width, 'height': height, 'fps': fps};

  factory CanvasSettings.fromJson(JsonMap json) => CanvasSettings(
    width: readInt(json, 'width', 1080).clamp(16, 8192),
    height: readInt(json, 'height', 1920).clamp(16, 8192),
    fps: readInt(json, 'fps', 30).clamp(1, 120),
  );

  @override
  bool operator ==(Object other) =>
      other is CanvasSettings &&
      other.width == width &&
      other.height == height &&
      other.fps == fps;

  @override
  int get hashCode => Object.hash(width, height, fps);
}
