import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/timeline/timeline.dart';
import '../../../core/utils/time_format.dart';
import '../../audio/application/audio_preview_controller.dart';
import '../../editor/application/selection.dart';
import '../../images/application/image_actions.dart';
import '../../projects/application/project_providers.dart';
import '../application/playback_controller.dart';
import 'composition_view.dart';

/// Área central: canvas vertical 9:16 e controles de reprodução.
class PreviewArea extends ConsumerWidget {
  const PreviewArea({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final canvas = ref.watch(projectProvider.select((s) => s?.project.canvas));
    final hasImages = ref.watch(
      projectProvider.select((s) => s?.project.images.isNotEmpty ?? false),
    );
    if (canvas == null) return const SizedBox.shrink();

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            child: Center(
              child: AspectRatio(
                aspectRatio: canvas.aspectRatio,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.canvasBackdrop,
                    borderRadius: BorderRadius.circular(SgMetrics.radiusLarge),
                    border: Border.all(color: c.borderStrong, width: 0.5),
                    boxShadow: [
                      BoxShadow(
                        color: c.shadow,
                        blurRadius: 30,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(SgMetrics.radiusLarge),
                    child: hasImages
                        ? const ColoredBox(
                            color: Colors.black,
                            child: CompositionView(),
                          )
                        : const _EmptyCanvas(),
                  ),
                ),
              ),
            ),
          ),
        ),
        const _TransportBar(),
      ],
    );
  }
}

class _EmptyCanvas extends ConsumerWidget {
  const _EmptyCanvas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SgEmptyState(
            icon: CupertinoIcons.photo_on_rectangle,
            title: 'Adicione imagens',
            message:
                'Arraste arquivos do Explorer para cá\nou use o botão abaixo',
          ),
          SgButton(
            label: 'Adicionar imagens…',
            icon: CupertinoIcons.plus,
            variant: SgButtonVariant.primary,
            onPressed: () => ImageActions.pickAndImport(context, ref),
          ),
        ],
      ),
    );
  }
}

/// Barra de transporte: imagem anterior, reproduzir/pausar, próxima e tempo.
class _TransportBar extends ConsumerWidget {
  const _TransportBar();

  /// Índice da imagem visível no cursor atual.
  static int? _currentIndex(Timeline? timeline, int frame) =>
      timeline?.stateAt(frame)?.clipIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final timeline = ref.watch(timelineProvider);
    final playback = ref.watch(playbackProvider);
    final canvas = ref.watch(projectProvider.select((s) => s?.project.canvas));
    final enabled = timeline != null && !timeline.isEmpty;
    final fps = timeline?.fps ?? 30;

    void go(int delta) {
      if (timeline == null || timeline.isEmpty) return;
      final index = _currentIndex(timeline, playback.frame) ?? 0;
      final target = (index + delta).clamp(0, timeline.clips.length - 1);
      ref
          .read(selectionProvider.notifier)
          .selectImage(timeline.clips[target].imageId);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: c.panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.border, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SgIconButton(
              icon: CupertinoIcons.backward_end_fill,
              tooltip: 'Imagem anterior (←)',
              onPressed: enabled ? () => go(-1) : null,
              iconSize: 13,
            ),
            const SizedBox(width: 2),
            SgIconButton(
              icon: playback.playing
                  ? CupertinoIcons.pause_fill
                  : CupertinoIcons.play_fill,
              tooltip: playback.playing
                  ? 'Pausar (Espaço)'
                  : 'Reproduzir (Espaço)',
              onPressed: enabled
                  ? ref.read(playbackProvider.notifier).toggle
                  : null,
              size: 32,
              iconSize: 16,
              color: c.textPrimary,
            ),
            const SizedBox(width: 2),
            SgIconButton(
              icon: CupertinoIcons.forward_end_fill,
              tooltip: 'Próxima imagem (→)',
              onPressed: enabled ? () => go(1) : null,
              iconSize: 13,
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 118,
              child: Text(
                '${formatTimecode(framesToMs(playback.frame, fps))}  /  '
                '${formatTimecode(timeline?.totalMs ?? 0)}',
                style: SgText.mono(c).copyWith(color: c.textPrimary),
              ),
            ),
            const SizedBox(width: 6),
            Consumer(
              builder: (context, ref, _) {
                final hasAudio = ref.watch(
                  projectProvider.select((s) => s?.project.audio != null),
                );
                final preview = ref.watch(audioPreviewProvider);
                return SgIconButton(
                  icon: preview.muted || !hasAudio
                      ? CupertinoIcons.speaker_slash_fill
                      : CupertinoIcons.speaker_2_fill,
                  tooltip: !hasAudio
                      ? 'Sem música'
                      : preview.error ??
                            (preview.muted
                                ? 'Ativar som do preview'
                                : 'Silenciar preview'),
                  color: preview.error != null ? c.warning : null,
                  iconSize: 14,
                  onPressed: hasAudio
                      ? ref.read(audioPreviewProvider.notifier).toggleMute
                      : null,
                );
              },
            ),
            const SizedBox(width: 6),
            Container(width: 0.5, height: 18, color: c.separator),
            const SizedBox(width: 12),
            if (canvas != null)
              Text(
                '${canvas.width} × ${canvas.height} · ${canvas.fps} fps',
                style: SgText.caption(c),
              ),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }
}
