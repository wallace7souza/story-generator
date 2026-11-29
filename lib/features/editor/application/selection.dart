import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/timeline/timeline.dart';
import '../../preview/application/playback_controller.dart';
import '../../projects/application/project_providers.dart';

/// Elemento selecionado no editor.
sealed class Selection {
  const Selection();
}

class NoSelection extends Selection {
  const NoSelection();
}

class ImageSelection extends Selection {
  const ImageSelection(this.imageId);

  final String imageId;

  @override
  bool operator ==(Object other) =>
      other is ImageSelection && other.imageId == imageId;

  @override
  int get hashCode => imageId.hashCode;
}

class OverlaySelection extends Selection {
  const OverlaySelection(this.overlayId);

  final String overlayId;

  @override
  bool operator ==(Object other) =>
      other is OverlaySelection && other.overlayId == overlayId;

  @override
  int get hashCode => overlayId.hashCode;
}

class AudioSelection extends Selection {
  const AudioSelection();

  @override
  bool operator ==(Object other) => other is AudioSelection;

  @override
  int get hashCode => 7;
}

class SelectionController extends Notifier<Selection> {
  @override
  Selection build() {
    // Trocar de projeto limpa a seleção.
    ref.watch(projectProvider.select((s) => s?.project.id));
    return const NoSelection();
  }

  /// Seleciona a imagem e posiciona o cursor onde ela está totalmente
  /// visível, para que o preview mostre o que está sendo editado.
  void selectImage(String id, {bool seek = true}) {
    state = ImageSelection(id);
    if (!seek) return;
    final clip = ref.read(timelineProvider)?.clipById(id);
    if (clip != null) {
      ref.read(playbackProvider.notifier).seek(clip.transitionEndFrame);
    }
  }

  /// Seleciona o overlay; se ele não estiver visível no cursor atual,
  /// leva o cursor ao início do seu intervalo.
  void selectOverlay(String id, {bool seek = true}) {
    state = OverlaySelection(id);
    if (!seek) return;
    final project = ref.read(projectProvider)?.project;
    final timeline = ref.read(timelineProvider);
    if (project == null || timeline == null || timeline.isEmpty) return;
    final overlay = project.overlays.where((o) => o.id == id).firstOrNull;
    if (overlay == null) return;
    final frame = ref.read(playbackProvider).frame;
    final ms = framesToMs(frame, timeline.fps);
    if (!overlay.isVisibleAt(ms, timeline.totalMs)) {
      ref
          .read(playbackProvider.notifier)
          .seek(msToFrames(overlay.startMs, timeline.fps));
    }
  }

  void selectAudio() => state = const AudioSelection();

  void clear() => state = const NoSelection();
}

final selectionProvider = NotifierProvider<SelectionController, Selection>(
  SelectionController.new,
);

/// Imagem selecionada, se ainda existir no projeto.
final selectedImageIdProvider = Provider<String?>((ref) {
  final selection = ref.watch(selectionProvider);
  if (selection is! ImageSelection) return null;
  final images = ref.watch(projectProvider.select((s) => s?.project.images));
  final exists = images?.any((i) => i.id == selection.imageId) ?? false;
  return exists ? selection.imageId : null;
});

/// Overlay selecionado, se ainda existir no projeto.
final selectedOverlayIdProvider = Provider<String?>((ref) {
  final selection = ref.watch(selectionProvider);
  if (selection is! OverlaySelection) return null;
  final overlays = ref.watch(
    projectProvider.select((s) => s?.project.overlays),
  );
  final exists = overlays?.any((o) => o.id == selection.overlayId) ?? false;
  return exists ? selection.overlayId : null;
});

/// A música está selecionada (e existe)?
final audioSelectedProvider = Provider<bool>((ref) {
  final selection = ref.watch(selectionProvider);
  final hasAudio = ref.watch(
    projectProvider.select((s) => s?.project.audio != null),
  );
  return selection is AudioSelection && hasAudio;
});
