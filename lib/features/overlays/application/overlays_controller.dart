import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/composition/composition.dart';
import '../../../core/models/models.dart';
import '../../../core/services/asset_importer.dart';
import '../../editor/application/selection.dart';
import '../../images/application/images_controller.dart';
import '../../projects/application/project_providers.dart';

/// Duração mínima de exibição de um overlay.
const int minOverlayMs = 100;

/// Resultado de uma importação de overlays.
class OverlayImportResult {
  const OverlayImportResult({required this.added, required this.rejected});

  final List<OverlayItem> added;
  final List<String> rejected;
}

/// Operações sobre os overlays do projeto aberto.
///
/// A ordem da lista define a sobreposição: o último fica por cima.
class OverlaysController {
  OverlaysController(this.ref);

  final Ref ref;
  static const _uuid = Uuid();

  ProjectController get _project => ref.read(projectProvider.notifier);

  Future<OverlayImportResult> importFiles(List<String> paths) async {
    final session = ref.read(projectProvider);
    if (session == null) {
      return const OverlayImportResult(added: [], rejected: []);
    }
    final importer = ref.read(assetImporterProvider);
    final probe = ref.read(imageProbeProvider);
    final canvas = session.project.canvas;

    final added = <OverlayItem>[];
    final rejected = <String>[];
    for (final path in paths) {
      if (!AssetKind.overlay.accepts(path)) {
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
          AssetKind.overlay,
        );
        final (w, h) = Composition.initialOverlaySize(
          canvas: canvas,
          sourceWidth: size.width,
          sourceHeight: size.height,
        );
        added.add(
          OverlayItem(
            id: _uuid.v4(),
            path: relative,
            name: p.basenameWithoutExtension(path),
            width: w,
            height: h,
            x: canvas.width / 2,
            y: canvas.height / 2,
          ),
        );
      } catch (_) {
        rejected.add(p.basename(path));
      }
    }

    if (added.isNotEmpty) {
      _project.update(
        (project) =>
            project.copyWith(overlays: [...project.overlays, ...added]),
      );
      ref.read(selectionProvider.notifier).selectOverlay(added.last.id);
    }
    return OverlayImportResult(added: added, rejected: rejected);
  }

  void remove(String id) {
    final overlays = ref.read(projectProvider)?.project.overlays ?? const [];
    final index = overlays.indexWhere((o) => o.id == id);
    if (index < 0) return;
    _project.update(
      (project) =>
          project.copyWith(overlays: [...project.overlays]..removeAt(index)),
    );
    final remaining = ref.read(projectProvider)?.project.overlays ?? const [];
    final selection = ref.read(selectionProvider.notifier);
    if (remaining.isEmpty) {
      selection.clear();
    } else {
      selection.selectOverlay(
        remaining[index.clamp(0, remaining.length - 1)].id,
        seek: false,
      );
    }
  }

  void reorder(int oldIndex, int newIndex) {
    _project.update((project) {
      final list = [...project.overlays];
      if (oldIndex < 0 || oldIndex >= list.length) return project;
      final item = list.removeAt(oldIndex);
      list.insert(newIndex.clamp(0, list.length), item);
      return project.copyWith(overlays: list);
    });
  }

  void updateOverlay(String id, OverlayItem Function(OverlayItem) change) {
    _project.update((project) {
      final index = project.overlays.indexWhere((o) => o.id == id);
      if (index < 0) return project;
      final updated = change(project.overlays[index]);
      if (identical(updated, project.overlays[index])) return project;
      return project.copyWith(
        overlays: [...project.overlays]..[index] = updated,
      );
    });
  }

  /// Define o intervalo garantindo `0 ≤ início` e `fim − início ≥ mínimo`.
  /// [endMs] nulo significa "até o fim do vídeo".
  void setInterval(String id, {required int startMs, required int? endMs}) {
    final start = math.max(0, startMs);
    final end = endMs == null ? null : math.max(endMs, start + minOverlayMs);
    updateOverlay(id, (o) => o.copyWith(startMs: start, endMs: () => end));
  }

  /// Desloca o intervalo inteiro por [deltaMs], sem passar do início.
  void shiftInterval(String id, int deltaMs, {required int totalMs}) {
    updateOverlay(id, (o) {
      final end = o.effectiveEndMs(totalMs);
      final length = end - o.startMs;
      final start = math.max(0, o.startMs + deltaMs);
      return o.copyWith(
        startMs: start,
        endMs: () => o.endMs == null && deltaMs <= 0 ? null : start + length,
      );
    });
  }
}

final overlaysControllerProvider = Provider<OverlaysController>(
  OverlaysController.new,
);
