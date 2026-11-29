import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/json_utils.dart';
import '../utils/slugify.dart';
import 'app_paths.dart';
import 'atomic_file_writer.dart';

/// Projeto carregado do disco, com a pasta onde ele vive.
class LoadedProject {
  const LoadedProject({
    required this.project,
    required this.directory,
    this.recoveredFromBackup = false,
  });

  final Project project;
  final String directory;
  final bool recoveredFromBackup;

  ProjectLayout get layout => ProjectLayout(directory);
}

/// Resumo exibido no navegador de projetos.
class ProjectSummary {
  const ProjectSummary({
    required this.id,
    required this.name,
    required this.directory,
    required this.updatedAt,
    required this.imageCount,
  });

  final String id;
  final String name;
  final String directory;
  final DateTime updatedAt;
  final int imageCount;
}

class ProjectLoadException implements Exception {
  const ProjectLoadException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

/// Cria, abre, salva e duplica projetos na biblioteca.
class ProjectRepository {
  ProjectRepository({
    required this.paths,
    this.writer = const AtomicFileWriter(),
    Uuid? uuid,
    DateTime Function()? clock,
  }) : _uuid = uuid ?? const Uuid(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  final AppPaths paths;
  final AtomicFileWriter writer;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Cria um projeto vazio em uma nova pasta dentro de `projects/`.
  Future<LoadedProject> create(
    String name, {
    ExportSettings export = const ExportSettings(),
  }) async {
    final now = _clock();
    final project = Project(
      id: _uuid.v4(),
      name: name.trim().isEmpty ? 'Sem título' : name.trim(),
      createdAt: now,
      updatedAt: now,
      export: export,
    );
    final directory = await _allocateDirectory(project.name, project.id);
    final layout = ProjectLayout(directory);
    await layout.ensureStructure();
    await save(directory, project);
    return LoadedProject(project: project, directory: directory);
  }

  /// Abre o projeto contido em [directory].
  Future<LoadedProject> open(String directory) async {
    final layout = ProjectLayout(directory);
    final file = File(layout.projectFile);
    final hasBackup = await File(
      AtomicFileWriter.backupPath(layout.projectFile),
    ).exists();
    if (!await file.exists() && !hasBackup) {
      throw ProjectLoadException(
        'Nenhum project.json encontrado em "$directory".',
      );
    }
    try {
      final result = await writer.readWithFallback(layout.projectFile, (text) {
        final decoded = jsonDecode(text);
        if (decoded is! Map) {
          throw const FormatException('project.json não é um objeto JSON.');
        }
        final migrated = ProjectMigrator.migrate(
          decoded.cast<String, Object?>(),
        );
        final project = Project.fromJson(migrated);
        if (project.id.isEmpty) {
          throw const FormatException('project.json sem id.');
        }
        return project;
      });
      await layout.ensureStructure();
      final loaded = LoadedProject(
        project: result.value,
        directory: directory,
        recoveredFromBackup: result.recoveredFromBackup,
      );
      await cleanupUnreferencedAssets(loaded);
      return loaded;
    } on UnsupportedSchemaException catch (e) {
      throw ProjectLoadException(e.toString(), e);
    } catch (e) {
      throw ProjectLoadException(
        'Não foi possível abrir o projeto em "$directory": $e',
        e,
      );
    }
  }

  /// Remove de `assets/` as cópias que o projeto não referencia mais
  /// (ex.: imagens removidas da sequência). Os originais do usuário, fora da
  /// pasta do projeto, nunca são tocados. Retorna quantos arquivos saíram.
  Future<int> cleanupUnreferencedAssets(LoadedProject loaded) async {
    final project = loaded.project;
    final referenced = {
      for (final i in project.images) loaded.layout.resolve(i.path),
      for (final o in project.overlays) loaded.layout.resolve(o.path),
      if (project.audio != null) loaded.layout.resolve(project.audio!.path),
    }.map((path) => p.normalize(path).toLowerCase()).toSet();

    var removed = 0;
    for (final folder in [
      ProjectLayout.imagesRel,
      ProjectLayout.overlaysRel,
      ProjectLayout.audioRel,
    ]) {
      final dir = Directory(loaded.layout.resolve(folder));
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        if (referenced.contains(p.normalize(entity.path).toLowerCase())) {
          continue;
        }
        try {
          await entity.delete();
          removed++;
        } on FileSystemException {
          // Arquivo em uso: tenta de novo na próxima abertura.
        }
      }
    }
    return removed;
  }

  /// Grava [project] de forma atômica, com backup da versão anterior.
  Future<void> save(String directory, Project project) =>
      writer.writeJson(ProjectLayout(directory).projectFile, project.toJson());

  /// Lista os projetos da biblioteca, do mais recente para o mais antigo.
  Future<List<ProjectSummary>> list() async {
    final root = Directory(paths.projectsDir);
    if (!await root.exists()) return const [];
    final result = <ProjectSummary>[];
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! Directory) continue;
      final summary = await _summarize(entity.path);
      if (summary != null) result.add(summary);
    }
    result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return result;
  }

  /// Duplica o projeto (incluindo assets, exceto `output/`) com novo id e nome.
  Future<LoadedProject> saveCopy(LoadedProject source, String newName) async {
    final now = _clock();
    final copy = source.project.copyWith(
      id: _uuid.v4(),
      name: newName.trim().isEmpty
          ? '${source.project.name} (cópia)'
          : newName.trim(),
      createdAt: now,
      updatedAt: now,
    );
    final directory = await _allocateDirectory(copy.name, copy.id);
    await _copyDirectory(
      Directory(source.directory),
      Directory(directory),
      skipTopLevel: {
        ProjectLayout.outputRel,
        ProjectLayout.projectFileName,
        AtomicFileWriter.backupPath(ProjectLayout.projectFileName),
        AtomicFileWriter.tmpPath(ProjectLayout.projectFileName),
      },
    );
    await ProjectLayout(directory).ensureStructure();
    await save(directory, copy);
    return LoadedProject(project: copy, directory: directory);
  }

  Future<ProjectSummary?> _summarize(String directory) async {
    final file = File(ProjectLayout(directory).projectFile);
    if (!await file.exists()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final json = decoded.cast<String, Object?>();
      final id = readString(json, 'id');
      if (id.isEmpty) return null;
      final stat = await file.stat();
      return ProjectSummary(
        id: id,
        name: readString(json, 'name', p.basename(directory)),
        directory: directory,
        updatedAt: readDate(json, 'updatedAt', stat.modified.toUtc()),
        imageCount: readMapList(json, 'images').length,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> _allocateDirectory(String name, String id) async {
    await Directory(paths.projectsDir).create(recursive: true);
    final base = '${slugify(name)}-${id.substring(0, 8)}';
    var candidate = p.join(paths.projectsDir, base);
    var n = 2;
    while (await Directory(candidate).exists()) {
      candidate = p.join(paths.projectsDir, '$base-$n');
      n++;
    }
    await Directory(candidate).create(recursive: true);
    return candidate;
  }

  static Future<void> _copyDirectory(
    Directory source,
    Directory target, {
    Set<String> skipTopLevel = const {},
  }) async {
    await target.create(recursive: true);
    await for (final entity in source.list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (skipTopLevel.contains(name)) continue;
      final destination = p.join(target.path, name);
      if (entity is Directory) {
        await _copyDirectory(entity, Directory(destination));
      } else if (entity is File) {
        await entity.copy(destination);
      }
    }
  }
}
