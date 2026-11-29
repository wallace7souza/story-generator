import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  void selectOverlay(String id) => state = OverlaySelection(id);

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
