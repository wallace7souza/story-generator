/// Leitura tolerante de campos JSON.
///
/// Projetos podem ser editados manualmente ou vir de versões antigas, então
/// campos ausentes ou com tipo inesperado recebem um valor padrão em vez de
/// derrubar o carregamento inteiro.
library;

typedef JsonMap = Map<String, Object?>;

String readString(JsonMap json, String key, [String fallback = '']) {
  final value = json[key];
  return value is String ? value : fallback;
}

String? readStringOrNull(JsonMap json, String key) {
  final value = json[key];
  return value is String ? value : null;
}

int readInt(JsonMap json, String key, [int fallback = 0]) {
  final value = json[key];
  if (value is int) return value;
  if (value is num) return value.round();
  return fallback;
}

int? readIntOrNull(JsonMap json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num) return value.round();
  return null;
}

double readDouble(JsonMap json, String key, [double fallback = 0]) {
  final value = json[key];
  return value is num ? value.toDouble() : fallback;
}

bool readBool(JsonMap json, String key, [bool fallback = false]) {
  final value = json[key];
  return value is bool ? value : fallback;
}

DateTime readDate(JsonMap json, String key, DateTime fallback) {
  final value = json[key];
  if (value is String) return DateTime.tryParse(value) ?? fallback;
  return fallback;
}

JsonMap readMap(JsonMap json, String key) {
  final value = json[key];
  return value is Map ? value.cast<String, Object?>() : <String, Object?>{};
}

List<JsonMap> readMapList(JsonMap json, String key) {
  final value = json[key];
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) item.cast<String, Object?>(),
  ];
}

/// Limite superior prático para durações em ms (~24 dias).
const int maxDurationMs = 1 << 31;
