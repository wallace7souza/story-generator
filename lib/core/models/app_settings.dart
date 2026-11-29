import '../utils/json_utils.dart';

enum AppThemePreference {
  dark('dark', 'Escuro'),
  light('light', 'Claro'),
  system('system', 'Sistema');

  const AppThemePreference(this.id, this.label);

  final String id;
  final String label;

  static AppThemePreference fromId(String? id) => values.firstWhere(
    (t) => t.id == id,
    orElse: () => AppThemePreference.dark,
  );
}

/// Entrada da lista de projetos recentes.
class RecentProject {
  const RecentProject({
    required this.id,
    required this.name,
    required this.directory,
    required this.openedAt,
  });

  final String id;
  final String name;

  /// Caminho absoluto da pasta do projeto.
  final String directory;
  final DateTime openedAt;

  JsonMap toJson() => {
    'id': id,
    'name': name,
    'directory': directory,
    'openedAt': openedAt.toUtc().toIso8601String(),
  };

  factory RecentProject.fromJson(JsonMap json) => RecentProject(
    id: readString(json, 'id'),
    name: readString(json, 'name'),
    directory: readString(json, 'directory'),
    openedAt: readDate(json, 'openedAt', DateTime.now().toUtc()),
  );
}

/// Preferências globais, persistidas em `settings/app.json`.
class AppSettings {
  const AppSettings({
    this.theme = AppThemePreference.dark,
    this.recentProjects = const [],
    this.lastProjectDirectory,
    this.defaultMaxSegmentMs = 60000,
  });

  static const int schemaVersion = 1;
  static const int maxRecent = 12;

  final AppThemePreference theme;
  final List<RecentProject> recentProjects;

  /// Projeto aberto quando o app foi fechado, para recuperação ao iniciar.
  final String? lastProjectDirectory;

  /// Limite de duração aplicado a novos projetos.
  final int defaultMaxSegmentMs;

  AppSettings copyWith({
    AppThemePreference? theme,
    List<RecentProject>? recentProjects,
    String? Function()? lastProjectDirectory,
    int? defaultMaxSegmentMs,
  }) => AppSettings(
    theme: theme ?? this.theme,
    recentProjects: recentProjects ?? this.recentProjects,
    lastProjectDirectory: lastProjectDirectory != null
        ? lastProjectDirectory()
        : this.lastProjectDirectory,
    defaultMaxSegmentMs: defaultMaxSegmentMs ?? this.defaultMaxSegmentMs,
  );

  /// Move (ou insere) o projeto para o topo da lista de recentes.
  AppSettings withRecent(RecentProject entry) {
    final list = [
      entry,
      ...recentProjects.where(
        (r) => r.id != entry.id && r.directory != entry.directory,
      ),
    ];
    return copyWith(recentProjects: list.take(maxRecent).toList());
  }

  AppSettings withoutRecent(String directory) => copyWith(
    recentProjects: recentProjects
        .where((r) => r.directory != directory)
        .toList(),
  );

  JsonMap toJson() => {
    'schemaVersion': schemaVersion,
    'theme': theme.id,
    'recentProjects': [for (final r in recentProjects) r.toJson()],
    'lastProjectDirectory': lastProjectDirectory,
    'defaultMaxSegmentMs': defaultMaxSegmentMs,
  };

  factory AppSettings.fromJson(JsonMap json) => AppSettings(
    theme: AppThemePreference.fromId(readStringOrNull(json, 'theme')),
    recentProjects: readMapList(
      json,
      'recentProjects',
    ).map(RecentProject.fromJson).where((r) => r.directory.isNotEmpty).toList(),
    lastProjectDirectory: readStringOrNull(json, 'lastProjectDirectory'),
    defaultMaxSegmentMs: readInt(
      json,
      'defaultMaxSegmentMs',
      60000,
    ).clamp(5000, 10 * 60 * 1000),
  );
}
