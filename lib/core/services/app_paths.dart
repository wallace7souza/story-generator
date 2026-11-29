import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Localização dos dados do aplicativo no disco.
///
/// ```
/// <Documentos>/StoryGenerator/
///   projects/<pasta-do-projeto>/project.json
///   settings/app.json
/// ```
class AppPaths {
  AppPaths(this.root);

  /// Pasta raiz `StoryGenerator`.
  final String root;

  static const String folderName = 'StoryGenerator';

  /// Resolve a raiz dentro da pasta Documentos do usuário.
  static Future<AppPaths> resolve() async {
    final documents = await getApplicationDocumentsDirectory();
    return AppPaths(p.join(documents.path, folderName));
  }

  String get projectsDir => p.join(root, 'projects');
  String get settingsDir => p.join(root, 'settings');
  String get settingsFile => p.join(settingsDir, 'app.json');

  Future<void> ensureCreated() async {
    await Directory(projectsDir).create(recursive: true);
    await Directory(settingsDir).create(recursive: true);
  }
}

/// Estrutura interna de uma pasta de projeto.
class ProjectLayout {
  const ProjectLayout(this.directory);

  final String directory;

  static const String projectFileName = 'project.json';
  static const String imagesRel = 'assets/images';
  static const String overlaysRel = 'assets/overlays';
  static const String audioRel = 'assets/audio';
  static const String outputRel = 'output';

  String get projectFile => p.join(directory, projectFileName);
  String get outputDir => p.join(directory, outputRel);

  /// Converte um caminho relativo do projeto (com `/`) em absoluto.
  String resolve(String relativePath) =>
      p.normalize(p.joinAll([directory, ...relativePath.split('/')]));

  /// Converte um caminho absoluto dentro do projeto em relativo (com `/`).
  String relativize(String absolutePath) =>
      p.split(p.relative(absolutePath, from: directory)).join('/');

  Future<void> ensureStructure() async {
    for (final rel in [imagesRel, overlaysRel, audioRel, outputRel]) {
      await Directory(resolve(rel)).create(recursive: true);
    }
  }
}
