import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_controls.dart';
import '../../../app/widgets/sg_inputs.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/models/models.dart';
import '../../../core/timeline/timeline.dart';
import '../../projects/application/project_providers.dart';
import '../application/images_controller.dart';

/// Propriedades da imagem selecionada.
class ImageInspector extends ConsumerWidget {
  const ImageInspector({super.key, required this.imageId});

  final String imageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final session = ref.watch(projectProvider);
    final timeline = ref.watch(timelineProvider);
    if (session == null) return const SizedBox.shrink();
    final images = session.project.images;
    final index = images.indexWhere((i) => i.id == imageId);
    if (index < 0) return const SizedBox.shrink();
    final image = images[index];
    final clip = timeline?.clipById(imageId);
    final fps = session.project.canvas.fps;
    final controller = ref.read(imagesControllerProvider);
    void update(ImageItem Function(ImageItem) change) =>
        controller.updateImage(imageId, change);

    final isFirst = index == 0;
    final hasTransition = !isFirst && image.transition != TransitionType.none;

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        // Cabeçalho com miniatura
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  width: 36,
                  height: 64,
                  child: Image.file(
                    File(session.layout.resolve(image.path)),
                    fit: BoxFit.cover,
                    cacheWidth: 96,
                    gaplessPlayback: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.basename(image.path),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SgText.headline(c),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Imagem ${index + 1} de ${images.length}',
                      style: SgText.caption(c),
                    ),
                    if (image.sourceWidth != null)
                      Text(
                        '${image.sourceWidth} × ${image.sourceHeight} px',
                        style: SgText.caption(c),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        const SgDivider(indent: 14),

        // Exibição
        const SgSectionHeader(label: 'Exibição'),
        SgPropertyRow(
          label: 'Duração',
          child: SgNumberField(
            value: image.durationMs / 1000,
            min: ImageItem.minDurationMs / 1000,
            max: 600,
            step: 0.5,
            decimals: 1,
            suffix: 's',
            onChanged: (s) =>
                update((i) => i.copyWith(durationMs: (s * 1000).round())),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(110, 2, 14, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SgButton(
              label: 'Aplicar a todas',
              variant: SgButtonVariant.plain,
              onPressed: images.length < 2
                  ? null
                  : () => controller.applyDurationToAll(image.durationMs),
            ),
          ),
        ),
        const SgDivider(indent: 14),

        // Transição de entrada
        const SgSectionHeader(label: 'Transição de entrada'),
        if (isFirst)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Text(
              'A primeira imagem não tem transição de entrada.',
              style: SgText.caption(c),
            ),
          )
        else ...[
          SgPropertyRow(
            label: 'Tipo',
            child: SgPopupButton<TransitionType>(
              value: image.transition,
              items: {for (final t in TransitionType.values) t: t.label},
              onChanged: (t) => update((i) => i.copyWith(transition: t)),
            ),
          ),
          SgPropertyRow(
            label: 'Duração',
            child: SgNumberField(
              value: image.transitionDurationMs / 1000,
              min: 0,
              max: 10,
              step: 0.1,
              decimals: 1,
              suffix: 's',
              enabled: hasTransition,
              onChanged: (s) => update(
                (i) => i.copyWith(transitionDurationMs: (s * 1000).round()),
              ),
            ),
          ),
          if (hasTransition && clip != null && clip.transitionWasClamped)
            Padding(
              padding: const EdgeInsets.fromLTRB(110, 2, 14, 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    CupertinoIcons.exclamationmark_triangle_fill,
                    size: 12,
                    color: c.warning,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Limitada a ${(framesToMs(clip.transitionFrames, fps) / 1000).toStringAsFixed(1).replaceAll('.', ',')} s '
                      'pela duração desta imagem ou da anterior.',
                      style: SgText.caption(c),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(110, 2, 14, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SgButton(
                label: 'Aplicar a todas',
                variant: SgButtonVariant.plain,
                onPressed: images.length < 2
                    ? null
                    : () => controller.applyTransitionToAll(
                        image.transition,
                        image.transitionDurationMs,
                      ),
              ),
            ),
          ),
        ],
        const SgDivider(indent: 14),

        // Enquadramento
        SgSectionHeader(
          label: 'Enquadramento',
          trailing: SgIconButton(
            icon: CupertinoIcons.arrow_counterclockwise,
            tooltip: 'Redefinir zoom e posição',
            size: 22,
            iconSize: 13,
            onPressed:
                image.zoom == 1 && image.offsetX == 0 && image.offsetY == 0
                ? null
                : () => update(
                    (i) => i.copyWith(zoom: 1, offsetX: 0, offsetY: 0),
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
          child: SgSegmentedControl<FitMode>(
            segments: {for (final m in FitMode.values) m: m.label},
            selected: image.fitMode,
            onChanged: (m) => update((i) => i.copyWith(fitMode: m)),
          ),
        ),
        SgPropertyRow(
          label: 'Zoom',
          child: Row(
            children: [
              Expanded(
                child: SgSlider(
                  value: image.zoom,
                  min: 0.1,
                  max: 5,
                  onChanged: (z) => update((i) => i.copyWith(zoom: z)),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 70,
                child: SgNumberField(
                  value: image.zoom * 100,
                  min: 10,
                  max: 1000,
                  step: 5,
                  suffix: '%',
                  onChanged: (v) => update((i) => i.copyWith(zoom: v / 100)),
                ),
              ),
            ],
          ),
        ),
        SgPropertyRow(
          label: 'Posição',
          child: Row(
            children: [
              Expanded(
                child: SgNumberField(
                  value: image.offsetX,
                  step: 10,
                  suffix: 'X',
                  onChanged: (v) => update((i) => i.copyWith(offsetX: v)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SgNumberField(
                  value: image.offsetY,
                  step: 10,
                  suffix: 'Y',
                  onChanged: (v) => update((i) => i.copyWith(offsetY: v)),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Text(
            'Dica: no preview, arraste para posicionar e use a roda do mouse '
            'para ajustar o zoom.',
            style: SgText.caption(c).copyWith(height: 1.4),
          ),
        ),
      ],
    );
  }
}
