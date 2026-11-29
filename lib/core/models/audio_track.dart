import '../utils/json_utils.dart';

/// Trilha musical do projeto.
class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.path,
    this.name = '',
    this.sourceDurationMs,
    this.volume = 1.0,
    this.startOffsetMs = 0,
    this.endOffsetMs,
    this.fadeInMs = 0,
    this.fadeOutMs = 0,
    this.loop = true,
    this.trimToProject = true,
  });

  final String id;

  /// Caminho relativo à pasta do projeto, sempre com `/`.
  final String path;
  final String name;

  /// Duração do arquivo original (obtida via ffprobe), se conhecida.
  final int? sourceDurationMs;

  /// 0 a 2 (1 = volume original).
  final double volume;

  /// Ponto inicial dentro do arquivo de áudio.
  final int startOffsetMs;

  /// Ponto final opcional dentro do arquivo de áudio.
  final int? endOffsetMs;

  final int fadeInMs;
  final int fadeOutMs;

  /// Repete o trecho selecionado até cobrir o projeto.
  final bool loop;

  /// Corta o áudio na duração total do projeto.
  final bool trimToProject;

  AudioTrack copyWith({
    String? path,
    String? name,
    int? Function()? sourceDurationMs,
    double? volume,
    int? startOffsetMs,
    int? Function()? endOffsetMs,
    int? fadeInMs,
    int? fadeOutMs,
    bool? loop,
    bool? trimToProject,
  }) => AudioTrack(
    id: id,
    path: path ?? this.path,
    name: name ?? this.name,
    sourceDurationMs: sourceDurationMs != null
        ? sourceDurationMs()
        : this.sourceDurationMs,
    volume: volume ?? this.volume,
    startOffsetMs: startOffsetMs ?? this.startOffsetMs,
    endOffsetMs: endOffsetMs != null ? endOffsetMs() : this.endOffsetMs,
    fadeInMs: fadeInMs ?? this.fadeInMs,
    fadeOutMs: fadeOutMs ?? this.fadeOutMs,
    loop: loop ?? this.loop,
    trimToProject: trimToProject ?? this.trimToProject,
  );

  JsonMap toJson() => {
    'id': id,
    'path': path,
    'name': name,
    'sourceDurationMs': sourceDurationMs,
    'volume': volume,
    'startOffsetMs': startOffsetMs,
    'endOffsetMs': endOffsetMs,
    'fadeInMs': fadeInMs,
    'fadeOutMs': fadeOutMs,
    'loop': loop,
    'trimToProject': trimToProject,
  };

  factory AudioTrack.fromJson(JsonMap json) => AudioTrack(
    id: readString(json, 'id'),
    path: readString(json, 'path'),
    name: readString(json, 'name'),
    sourceDurationMs: readIntOrNull(json, 'sourceDurationMs'),
    volume: readDouble(json, 'volume', 1).clamp(0, 2),
    startOffsetMs: readInt(json, 'startOffsetMs').clamp(0, maxDurationMs),
    endOffsetMs: readIntOrNull(json, 'endOffsetMs'),
    fadeInMs: readInt(json, 'fadeInMs').clamp(0, maxDurationMs),
    fadeOutMs: readInt(json, 'fadeOutMs').clamp(0, maxDurationMs),
    loop: readBool(json, 'loop', true),
    trimToProject: readBool(json, 'trimToProject', true),
  );
}
