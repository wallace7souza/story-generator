import '../utils/json_utils.dart';

/// Configurações de exportação específicas do projeto.
class ExportSettings {
  const ExportSettings({this.maxSegmentDurationMs = defaultMaxSegmentMs});

  static const int defaultMaxSegmentMs = 60000;
  static const int minSegmentMs = 5000;
  static const int maxSegmentMs = 10 * 60 * 1000;

  /// Duração máxima de cada arquivo exportado.
  final int maxSegmentDurationMs;

  ExportSettings copyWith({int? maxSegmentDurationMs}) => ExportSettings(
    maxSegmentDurationMs: maxSegmentDurationMs ?? this.maxSegmentDurationMs,
  );

  JsonMap toJson() => {'maxSegmentDurationMs': maxSegmentDurationMs};

  factory ExportSettings.fromJson(JsonMap json) => ExportSettings(
    maxSegmentDurationMs: readInt(
      json,
      'maxSegmentDurationMs',
      defaultMaxSegmentMs,
    ).clamp(minSegmentMs, maxSegmentMs),
  );

  @override
  bool operator ==(Object other) =>
      other is ExportSettings &&
      other.maxSegmentDurationMs == maxSegmentDurationMs;

  @override
  int get hashCode => maxSegmentDurationMs.hashCode;
}
