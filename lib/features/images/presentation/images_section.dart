import 'dart:io';
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_interactive.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/time_format.dart';
import '../../editor/application/selection.dart';
import '../../projects/application/project_providers.dart';
import '../application/image_actions.dart';
import '../application/images_controller.dart';

/// Lista de imagens principais: seleção, reordenação por arrastar e remoção.
class ImagesSection extends ConsumerWidget {
  const ImagesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(projectProvider);
    final selectedId = ref.watch(selectedImageIdProvider);
    final images = session?.project.images ?? const <ImageItem>[];
    final controller = ref.read(imagesControllerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SgSectionHeader(
          label: images.isEmpty ? 'Imagens' : 'Imagens · ${images.length}',
          trailing: SgIconButton(
            icon: CupertinoIcons.plus,
            tooltip: 'Adicionar imagens',
            size: 22,
            iconSize: 13,
            onPressed: () => ImageActions.pickAndImport(context, ref),
          ),
        ),
        if (images.isEmpty)
          const SgEmptyState(
            icon: CupertinoIcons.photo_on_rectangle,
            title: 'Nenhuma imagem',
            message: 'JPG, PNG ou WebP · arraste para cá',
            compact: true,
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            itemCount: images.length,
            onReorder: (oldIndex, newIndex) {
              // O índice recebido conta a posição antes da remoção.
              if (newIndex > oldIndex) newIndex -= 1;
              controller.reorder(oldIndex, newIndex);
            },
            proxyDecorator: (child, index, animation) => AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                final t = Curves.easeOut.transform(animation.value);
                return Transform.scale(
                  scale: lerpDouble(1, 1.03, t),
                  child: Material(
                    color: Colors.transparent,
                    elevation: lerpDouble(0, 10, t)!,
                    shadowColor: context.sg.shadow,
                    borderRadius: BorderRadius.circular(SgMetrics.radius),
                    child: child,
                  ),
                );
              },
              child: child,
            ),
            itemBuilder: (context, i) {
              final image = images[i];
              return ReorderableDragStartListener(
                key: ValueKey(image.id),
                index: i,
                child: _ImageRow(
                  index: i,
                  image: image,
                  file: File(session!.layout.resolve(image.path)),
                  selected: image.id == selectedId,
                  onTap: () => ref
                      .read(selectionProvider.notifier)
                      .selectImage(image.id),
                  onRemove: () => controller.remove(image.id),
                ),
              );
            },
          ),
        if (images.isNotEmpty) const SizedBox(height: 4),
      ],
    );
  }
}

class _ImageRow extends StatelessWidget {
  const _ImageRow({
    required this.index,
    required this.image,
    required this.file,
    required this.selected,
    required this.onTap,
    required this.onRemove,
  });

  final int index;
  final ImageItem image;
  final File file;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final transition = index > 0 && image.transition != TransitionType.none
        ? '  ·  ${image.transition.label.toLowerCase()}'
        : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: SgInteractive(
        onTap: onTap,
        builder: (context, hovered, pressed) => AnimatedContainer(
          duration: SgMetrics.fast,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            color: selected
                ? c.selection
                : hovered
                ? c.control
                : Colors.transparent,
            borderRadius: BorderRadius.circular(SgMetrics.radius),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 18,
                child: Text(
                  '${index + 1}',
                  style: SgText.caption(
                    c,
                  ).copyWith(color: selected ? c.accent : null),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 27,
                  height: 48,
                  child: Image.file(
                    file,
                    fit: BoxFit.cover,
                    cacheWidth: 64,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => Container(
                      color: c.control,
                      child: Icon(
                        CupertinoIcons.exclamationmark_triangle,
                        size: 12,
                        color: c.warning,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.basename(image.path),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SgText.body(c),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${formatDurationShort(image.durationMs)}$transition',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SgText.caption(c),
                    ),
                  ],
                ),
              ),
              AnimatedOpacity(
                duration: SgMetrics.fast,
                opacity: hovered || selected ? 1 : 0,
                child: SgIconButton(
                  icon: CupertinoIcons.xmark_circle_fill,
                  tooltip: 'Remover da sequência (Delete)',
                  size: 22,
                  iconSize: 14,
                  onPressed: hovered || selected ? onRemove : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
