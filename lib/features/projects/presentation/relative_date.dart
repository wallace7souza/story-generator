/// Data relativa em português ("agora", "há 5 min", "ontem", "12/03/2026").
String relativeDate(DateTime date, {DateTime? now}) {
  final reference = (now ?? DateTime.now()).toLocal();
  final local = date.toLocal();
  final diff = reference.difference(local);
  if (diff.inSeconds < 60) return 'agora';
  if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
  final today = DateTime(reference.year, reference.month, reference.day);
  final day = DateTime(local.year, local.month, local.day);
  final days = today.difference(day).inDays;
  String two(int v) => v.toString().padLeft(2, '0');
  final time = '${two(local.hour)}:${two(local.minute)}';
  if (days == 0) return 'hoje, $time';
  if (days == 1) return 'ontem, $time';
  if (days < 7) return 'há $days dias';
  return '${two(local.day)}/${two(local.month)}/${local.year}';
}
