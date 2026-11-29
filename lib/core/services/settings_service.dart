import 'dart:convert';
import 'dart:io';

import '../models/app_settings.dart';
import 'app_paths.dart';
import 'atomic_file_writer.dart';

/// Lê e grava `settings/app.json`.
class SettingsService {
  const SettingsService({
    required this.paths,
    this.writer = const AtomicFileWriter(),
  });

  final AppPaths paths;
  final AtomicFileWriter writer;

  /// Carrega as preferências; usa os padrões se o arquivo não existir
  /// ou estiver irrecuperável.
  Future<AppSettings> load() async {
    final file = File(paths.settingsFile);
    final hasBackup = await File(
      AtomicFileWriter.backupPath(paths.settingsFile),
    ).exists();
    if (!await file.exists() && !hasBackup) return const AppSettings();
    try {
      final result = await writer.readWithFallback(paths.settingsFile, (text) {
        final decoded = jsonDecode(text);
        if (decoded is! Map) throw const FormatException('app.json inválido');
        return AppSettings.fromJson(decoded.cast<String, Object?>());
      });
      return result.value;
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings settings) =>
      writer.writeJson(paths.settingsFile, settings.toJson());
}
