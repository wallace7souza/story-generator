import 'dart:io';

import 'package:path/path.dart' as p;

import '../utils/slugify.dart';
import 'app_paths.dart';

/// Categoria de arquivo importado para o projeto.
enum AssetKind {
  image(ProjectLayout.imagesRel, {'.jpg', '.jpeg', '.png', '.webp'}),
  overlay(ProjectLayout.overlaysRel, {'.png', '.jpg', '.jpeg', '.webp'}),
  audio(ProjectLayout.audioRel, {'.mp3', '.wav', '.aac', '.m4a'});

  const AssetKind(this.folder, this.extensions);

  /// Pasta relativa ao projeto.
  final String folder;

  /// Extensões aceitas, em minúsculas e com ponto.
  final Set<String> extensions;

  bool accepts(String path) =>
      extensions.contains(p.extension(path).toLowerCase());
}

class UnsupportedAssetException implements Exception {
  const UnsupportedAssetException(this.path, this.kind);

  final String path;
  final AssetKind kind;

  @override
  String toString() =>
      'Formato não suportado: ${p.basename(path)}. '
      'Use ${kind.extensions.map((e) => e.substring(1).toUpperCase()).join(', ')}.';
}

/// Copia arquivos externos para dentro da pasta do projeto.
///
/// O original nunca é alterado; o projeto passa a referenciar a cópia por
/// caminho relativo, então a pasta do projeto pode ser movida livremente.
class AssetImporter {
  const AssetImporter();

  /// Copia [sourcePath] e retorna o caminho relativo da cópia (com `/`).
  Future<String> import(
    ProjectLayout layout,
    String sourcePath,
    AssetKind kind,
  ) async {
    if (!kind.accepts(sourcePath)) {
      throw UnsupportedAssetException(sourcePath, kind);
    }
    final folder = Directory(layout.resolve(kind.folder));
    await folder.create(recursive: true);

    final ext = p.extension(sourcePath).toLowerCase();
    final base = slugify(
      p.basenameWithoutExtension(sourcePath),
      fallback: kind.name,
      maxLength: 60,
    );
    var name = '$base$ext';
    var n = 2;
    while (await File(p.join(folder.path, name)).exists()) {
      name = '$base-$n$ext';
      n++;
    }
    final destination = p.join(folder.path, name);
    await File(sourcePath).copy(destination);
    return layout.relativize(destination);
  }
}
