import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/models/models.dart';
import '../../../core/services/asset_importer.dart';
import '../../../core/services/image_probe.dart';
import '../../editor/application/selection.dart';
import '../../projects/application/project_providers.dart';

final imageProbeProvider = Provider<ImageProbe>((ref) => const ImageProbe());

/// Resultado de uma importação em lote.
class ImportResult {
  const ImportResult({required this.added, required this.rejected});

  final List<ImageItem> added;

  /// Nomes de arquivos ignorados (formato não suportado ou ilegível).
  final List<String> rejected;
}

/// Operações sobre as imagens principais do projeto aberto.
class ImagesController {
  ImagesController(this.ref);

  final Ref ref;
  static const _uuid = Uuid();

  ProjectController get _project => ref.read(projectProvider.notifier);

  /// Copia os arquivos para o projeto e os adiciona após a imagem
  /// selecionada (ou no fim).
  Future<ImportResult> importFiles(List<String> paths) async {
    final session = ref.read(projectProvider);
    if (session == null) return const ImportResult(added: [], rejected: []);
    final importer = ref.read(assetImporterProvider);
    final probe = ref.read(imageProbeProvider);

    final added = <ImageItem>[];
    final rejected = <String>[];
    for (final path in paths) {
      if (!AssetKind.image.accepts(path)) {
        rejected.add(p.basename(path));
        continue;
      }
      final size = await probe.dimensions(path);
      if (size == null) {
        rejected.add(p.basename(path));
        continue;
      }
      try {
        final relative = await importer.import(
          session.layout,
          path,
          AssetKind.image,
        );
        added.add(
          ImageItem(
            id: _uuid.v4(),
            path: relative,
            sourceWidth: size.width,
            sourceHeight: size.height,
          ),
        );
      } catch (_) {
        rejected.add(p.basename(path));
      }
    }

    if (added.isNotEmpty) {
      final selectedId = ref.read(selectedImageIdProvider);
      _project.update((project) {
        final list = [...project.images];
        final index = selectedId == null
            ? list.length
            : list.indexWhere((i) => i.id == selectedId) + 1;
        list.insertAll(index, added);
        return project.copyWith(images: list);
      });
      ref.read(selectionProvider.notifier).selectImage(added.first.id);
    }
    return ImportResult(added: added, rejected: rejected);
  }

  /// Remove a imagem da sequência. A cópia em `assets/` é apagada na próxima
  /// abertura do projeto (o original do usuário nunca é tocado).
  void remove(String id) {
    final images = ref.read(projectProvider)?.project.images ?? const [];
    final index = images.indexWhere((i) => i.id == id);
    if (index < 0) return;
    _project.update(
      (project) =>
          project.copyWith(images: [...project.images]..removeAt(index)),
    );
    // Seleciona a vizinha, como no Finder.
    final remaining = ref.read(projectProvider)?.project.images ?? const [];
    final selection = ref.read(selectionProvider.notifier);
    if (remaining.isEmpty) {
      selection.clear();
    } else {
      selection.selectImage(remaining[index.clamp(0, remaining.length - 1)].id);
    }
  }

  /// Move a imagem de [oldIndex] para [newIndex] (semântica de lista final).
  void reorder(int oldIndex, int newIndex) {
    _project.update((project) {
      final list = [...project.images];
      if (oldIndex < 0 || oldIndex >= list.length) return project;
      final item = list.removeAt(oldIndex);
      list.insert(newIndex.clamp(0, list.length), item);
      return project.copyWith(images: list);
    });
  }

  void updateImage(String id, ImageItem Function(ImageItem) change) {
    _project.update((project) {
      final index = project.images.indexWhere((i) => i.id == id);
      if (index < 0) return project;
      final updated = change(project.images[index]);
      if (identical(updated, project.images[index])) return project;
      return project.copyWith(images: [...project.images]..[index] = updated);
    });
  }

  /// Aplica a mesma duração de exibição a todas as imagens.
  void applyDurationToAll(int durationMs) {
    _project.update(
      (project) => project.copyWith(
        images: [
          for (final image in project.images)
            image.copyWith(durationMs: durationMs),
        ],
      ),
    );
  }

  /// Aplica a mesma transição (tipo e duração) a todas as imagens.
  void applyTransitionToAll(TransitionType type, int durationMs) {
    _project.update(
      (project) => project.copyWith(
        images: [
          for (final image in project.images)
            image.copyWith(transition: type, transitionDurationMs: durationMs),
        ],
      ),
    );
  }

  /// Preenche as dimensões originais de imagens antigas que não as têm.
  void backfillDimensions(String id, ImageDimensions size) {
    updateImage(
      id,
      (i) => i.sourceWidth == null
          ? i.copyWith(sourceWidth: size.width, sourceHeight: size.height)
          : i,
    );
  }
}

final imagesControllerProvider = Provider<ImagesController>(
  ImagesController.new,
);
