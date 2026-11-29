import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/services/app_paths.dart';
import '../../../core/services/asset_importer.dart';
import '../../../core/services/autosave_service.dart';
import '../../../core/services/project_repository.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/timeline/timeline.dart';

// ---------------------------------------------------------------------------
// Infraestrutura (sobrescrita em main.dart após a inicialização assíncrona).
// ---------------------------------------------------------------------------

final appPathsProvider = Provider<AppPaths>(
  (ref) => throw UnimplementedError('appPathsProvider deve ser sobrescrito'),
);

final initialSettingsProvider = Provider<AppSettings>(
  (ref) => const AppSettings(),
);

/// Projeto recuperado na inicialização (último aberto), se houver.
final initialProjectProvider = Provider<LoadedProject?>((ref) => null);

final projectRepositoryProvider = Provider<ProjectRepository>(
  (ref) => ProjectRepository(paths: ref.watch(appPathsProvider)),
);

final settingsServiceProvider = Provider<SettingsService>(
  (ref) => SettingsService(paths: ref.watch(appPathsProvider)),
);

final assetImporterProvider = Provider<AssetImporter>(
  (ref) => const AssetImporter(),
);

// ---------------------------------------------------------------------------
// Preferências globais
// ---------------------------------------------------------------------------

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(initialSettingsProvider);

  Future<void> update(AppSettings Function(AppSettings) change) async {
    state = change(state);
    try {
      await ref.read(settingsServiceProvider).save(state);
    } catch (_) {
      // Preferências são não-críticas: a próxima alteração tenta de novo.
    }
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

// ---------------------------------------------------------------------------
// Projeto aberto + autosave
// ---------------------------------------------------------------------------

class SaveStatusController extends Notifier<SaveStatus> {
  @override
  SaveStatus build() => SaveStatus.saved;

  void set(SaveStatus status) => state = status;
}

final saveStatusProvider = NotifierProvider<SaveStatusController, SaveStatus>(
  SaveStatusController.new,
);

/// Mantém o projeto aberto e grava cada alteração com debounce de 500 ms.
class ProjectController extends Notifier<LoadedProject?> {
  late final AutosaveService _autosave;

  ProjectRepository get _repo => ref.read(projectRepositoryProvider);

  @override
  LoadedProject? build() {
    _autosave = AutosaveService(
      save: _persist,
      onStatusChanged: (status, _) =>
          ref.read(saveStatusProvider.notifier).set(status),
    );
    ref.onDispose(_autosave.dispose);

    final initial = ref.read(initialProjectProvider);
    if (initial != null) {
      Future.microtask(() {
        // Regrava um project.json íntegro se foi preciso usar o backup.
        if (initial.recoveredFromBackup) _autosave.markDirty();
        return _registerOpened(initial);
      });
    }
    return initial;
  }

  Object? get lastSaveError => _autosave.lastError;

  Future<void> _persist() async {
    final current = state;
    if (current == null) return;
    await _repo.save(current.directory, current.project);
    // Mantém o nome na lista de recentes em dia (ex.: após renomear).
    final recent = ref
        .read(settingsProvider)
        .recentProjects
        .where((r) => r.directory == current.directory)
        .firstOrNull;
    if (recent != null && recent.name != current.project.name) {
      await _registerOpened(current);
    }
  }

  Future<LoadedProject> createProject(String name) async {
    await flush();
    final defaults = ref.read(settingsProvider).defaultMaxSegmentMs;
    final loaded = await _repo.create(
      name,
      export: ExportSettings(maxSegmentDurationMs: defaults),
    );
    state = loaded;
    ref.read(saveStatusProvider.notifier).set(SaveStatus.saved);
    await _registerOpened(loaded);
    return loaded;
  }

  /// Abre o projeto em [directory]. Lança [ProjectLoadException] se falhar;
  /// nesse caso o projeto atual continua aberto.
  Future<LoadedProject> openProject(String directory) async {
    await flush();
    final LoadedProject loaded;
    try {
      loaded = await _repo.open(directory);
    } on ProjectLoadException {
      await ref
          .read(settingsProvider.notifier)
          .update((s) => s.withoutRecent(directory));
      rethrow;
    }
    state = loaded;
    ref.read(saveStatusProvider.notifier).set(SaveStatus.saved);
    if (loaded.recoveredFromBackup) {
      // Regrava imediatamente para restaurar um project.json íntegro.
      _autosave.markDirty();
    }
    await _registerOpened(loaded);
    return loaded;
  }

  Future<void> closeProject() async {
    await flush();
    state = null;
    await ref
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(lastProjectDirectory: () => null));
  }

  /// Aplica uma alteração ao projeto e agenda o autosave.
  void update(Project Function(Project) change) {
    final current = state;
    if (current == null) return;
    final next = change(current.project);
    if (identical(next, current.project)) return;
    state = LoadedProject(
      project: next.copyWith(updatedAt: DateTime.now().toUtc()),
      directory: current.directory,
    );
    _autosave.markDirty();
  }

  void rename(String name) {
    final trimmed = name.trim();
    final current = state;
    if (trimmed.isEmpty || current == null || trimmed == current.project.name) {
      return;
    }
    update((p) => p.copyWith(name: trimmed));
  }

  /// Duplica o projeto atual; o original continua aberto.
  Future<LoadedProject?> saveCopy(String name) async {
    final current = state;
    if (current == null) return null;
    await flush();
    final copy = await _repo.saveCopy(current, name);
    await ref
        .read(settingsProvider.notifier)
        .update(
          (s) => s.withRecent(_recentOf(copy)).withRecent(_recentOf(current)),
        );
    return copy;
  }

  /// Grava imediatamente qualquer alteração pendente.
  Future<void> flush() => _autosave.flush();

  Future<void> _registerOpened(LoadedProject loaded) => ref
      .read(settingsProvider.notifier)
      .update(
        (s) => s
            .withRecent(_recentOf(loaded))
            .copyWith(lastProjectDirectory: () => loaded.directory),
      );

  static RecentProject _recentOf(LoadedProject loaded) => RecentProject(
    id: loaded.project.id,
    name: loaded.project.name,
    directory: loaded.directory,
    openedAt: DateTime.now().toUtc(),
  );
}

final projectProvider = NotifierProvider<ProjectController, LoadedProject?>(
  ProjectController.new,
);

/// Timeline global derivada das imagens do projeto aberto.
final timelineProvider = Provider<Timeline?>((ref) {
  final project = ref.watch(projectProvider.select((s) => s?.project));
  if (project == null) return null;
  return Timeline.build(project.images, fps: project.canvas.fps);
});
