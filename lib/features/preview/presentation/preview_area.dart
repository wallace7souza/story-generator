import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/utils/time_format.dart';
import '../../projects/application/project_providers.dart';

/// Área central: canvas vertical 9:16 e controles de reprodução.
///
/// Fase 1: canvas, indicador de tempo e controles (inativos). A composição
/// real (fit, zoom, posição, transições) chega nas Fases 2 e 3.
class PreviewArea extends ConsumerWidget {
  const PreviewArea({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final session = ref.watch(projectProvider);
    final timeline = ref.watch(timelineProvider);
    if (session == null) return const SizedBox.shrink();
    final canvas = session.project.canvas;
    final images = session.project.images;
    final hasContent = images.isNotEmpty;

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
                    child: hasContent
                        ? Image.file(
                            File(session.layout.resolve(images.first.path)),
                            fit: BoxFit.cover,
                            cacheHeight: 1280,
                            errorBuilder: (_, _, _) => const _CanvasPlaceholder(
                              icon: CupertinoIcons.exclamationmark_triangle,
                              title: 'Imagem não encontrada',
                            ),
                          )
                        : const _CanvasPlaceholder(
                            icon: CupertinoIcons.photo,
                            title: 'Adicione imagens',
                            message: 'O preview do story aparece aqui',
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
        _TransportBar(
          totalMs: timeline?.totalMs ?? 0,
          enabled: hasContent,
          canvasLabel: '${canvas.width} × ${canvas.height} · ${canvas.fps} fps',
        ),
      ],
    );
  }
}

class _CanvasPlaceholder extends StatelessWidget {
  const _CanvasPlaceholder({
    required this.icon,
    required this.title,
    this.message,
  });

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SgEmptyState(icon: icon, title: title, message: message),
    );
  }
}

class _TransportBar extends StatelessWidget {
  const _TransportBar({
    required this.totalMs,
    required this.enabled,
    required this.canvasLabel,
  });

  final int totalMs;
  final bool enabled;
  final String canvasLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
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
              tooltip: 'Imagem anterior',
              onPressed: enabled ? () {} : null,
              iconSize: 13,
            ),
            const SizedBox(width: 2),
            SgIconButton(
              icon: CupertinoIcons.play_fill,
              tooltip: 'Reproduzir (Espaço)',
              onPressed: enabled ? () {} : null,
              size: 32,
              iconSize: 16,
              color: c.textPrimary,
            ),
            const SizedBox(width: 2),
            SgIconButton(
              icon: CupertinoIcons.forward_end_fill,
              tooltip: 'Próxima imagem',
              onPressed: enabled ? () {} : null,
              iconSize: 13,
            ),
            const SizedBox(width: 12),
            Text(
              '${formatTimecode(0)}  /  ${formatTimecode(totalMs)}',
              style: SgText.mono(c).copyWith(color: c.textPrimary),
            ),
            const SizedBox(width: 12),
            Container(width: 0.5, height: 18, color: c.separator),
            const SizedBox(width: 12),
            Text(canvasLabel, style: SgText.caption(c)),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }
}
