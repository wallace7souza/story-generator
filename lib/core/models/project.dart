import '../utils/json_utils.dart';
import 'audio_track.dart';
import 'canvas_settings.dart';
import 'export_settings.dart';
import 'image_item.dart';
import 'overlay_item.dart';

/// Documento raiz de um projeto, persistido em `project.json`.
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.canvas = const CanvasSettings(),
    this.export = const ExportSettings(),
    this.images = const [],
    this.overlays = const [],
    this.audio,
  });

  /// Versão atual do formato do `project.json`.
  static const int schemaVersion = 1;

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final CanvasSettings canvas;
  final ExportSettings export;

  /// Imagens principais na ordem da sequência.
  final List<ImageItem> images;
  final List<OverlayItem> overlays;
  final AudioTrack? audio;

  Project copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    DateTime? updatedAt,
    CanvasSettings? canvas,
    ExportSettings? export,
    List<ImageItem>? images,
    List<OverlayItem>? overlays,
    AudioTrack? Function()? audio,
  }) => Project(
    id: id ?? this.id,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    canvas: canvas ?? this.canvas,
    export: export ?? this.export,
    images: images ?? this.images,
    overlays: overlays ?? this.overlays,
    audio: audio != null ? audio() : this.audio,
  );

  JsonMap toJson() => {
    'schemaVersion': schemaVersion,
    'id': id,
    'name': name,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'canvas': canvas.toJson(),
    'export': export.toJson(),
    // A ordem da lista é a fonte da verdade; o campo `order` é normalizado.
    'images': [
      for (var i = 0; i < images.length; i++)
        images[i].copyWith(order: i).toJson(),
    ],
    'overlays': [for (final o in overlays) o.toJson()],
    'audio': audio?.toJson(),
  };

  /// Constrói a partir de um JSON já migrado para [schemaVersion].
  factory Project.fromJson(JsonMap json) {
    final now = DateTime.now().toUtc();
    final images = readMapList(json, 'images').map(ImageItem.fromJson).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final audioJson = json['audio'];
    return Project(
      id: readString(json, 'id'),
      name: readString(json, 'name', 'Sem título'),
      createdAt: readDate(json, 'createdAt', now),
      updatedAt: readDate(json, 'updatedAt', now),
      canvas: CanvasSettings.fromJson(readMap(json, 'canvas')),
      export: ExportSettings.fromJson(readMap(json, 'export')),
      images: List.unmodifiable(images),
      overlays: List.unmodifiable(
        readMapList(json, 'overlays').map(OverlayItem.fromJson),
      ),
      audio: audioJson is Map
          ? AudioTrack.fromJson(audioJson.cast<String, Object?>())
          : null,
    );
  }
}
