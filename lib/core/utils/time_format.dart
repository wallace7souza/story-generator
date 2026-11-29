/// Formata milissegundos como `m:ss.d` (ex.: `1:05.3`).
String formatTimecode(int ms) {
  final clamped = ms < 0 ? 0 : ms;
  final totalTenths = clamped ~/ 100;
  final minutes = totalTenths ~/ 600;
  final seconds = (totalTenths ~/ 10) % 60;
  final tenths = totalTenths % 10;
  return '$minutes:${seconds.toString().padLeft(2, '0')}.$tenths';
}

/// Formata uma duração curta de forma legível (ex.: `32 s`, `1 min 5 s`).
String formatDurationShort(int ms) {
  if (ms < 60000 && ms % 1000 != 0) {
    return '${(ms / 1000).toStringAsFixed(1).replaceAll('.', ',')} s';
  }
  final seconds = (ms / 1000).round();
  if (seconds < 60) return '$seconds s';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return s == 0 ? '$m min' : '$m min $s s';
}
