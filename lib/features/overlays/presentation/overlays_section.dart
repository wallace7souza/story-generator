import 'dart:io';
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_interactive.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/time_format.dart';
import '../../editor/application/selection.dart';
import '../../projects/application/project_providers.dart';
import '../application/overlay_actions.dart';
import '../application/overlays_controller.dart';

/// Chave usada pelo editor para saber se arquivos foram soltos sobre a
/// seção de overlays (em vez da área de imagens).
final overlaysDropZoneKey = GlobalKey(debugLabel: 'overlays-drop-zone');

/// Lista de overlays: seleção, reordenação (camadas) e remoção.
class OverlaysSection extends ConsumerWidget {
  const OverlaysSection({super.key, this.dropHighlight = false});

  /// Destaca a seção enquanto arquivos são arrastados sobre ela.
  final bool dropHighlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final session = ref.watch(projectProvider);
    final selectedId = ref.watch(selectedOverlayIdProvider);
    final overlays = session?.project.overlays ?? const <OverlayItem>[];
    final controller = ref.read(overlaysControllerProvider);

    return AnimatedContainer(
      key: overlaysDropZoneKey,
      duration: SgMetrics.fast,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: dropHighlight ? c.accent.withValues(alpha: 0.10) : null,
        borderRadius: BorderRadius.circular(SgMetrics.radius),
        border: Border.all(
          color: dropHighlight ? c.accent : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SgSectionHeader(
            label: overlays.isEmpty
                ? 'Overlays'
                : 'Overlays · ${overlays.length}',
            padding: const EdgeInsets.fromLTRB(10, 14, 6, 6),
            trailing: SgIconButton(
              icon: CupertinoIcons.plus,
              tooltip: 'Adicionar overlay',
              size: 22,
              iconSize: 13,
              onPressed: () => OverlayActions.pickAndImport(context, ref),
            ),
          ),
          if (overlays.isEmpty)
            const SgEmptyState(
              icon: CupertinoIcons.square_stack_3d_up,
              title: 'Nenhum overlay',
              message: 'Logotipos, selos e molduras\narraste para cá',
              compact: true,
            )
          else
            // Exibida de cima para baixo como camadas: a do topo fica por cima.
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              itemCount: overlays.length,
              onReorder: (oldView, newView) {
                if (newView > oldView) newView -= 1;
                final n = overlays.length;
                controller.reorder(n - 1 - oldView, n - 1 - newView);
              },
              proxyDecorator: (child, index, animation) => AnimatedBuilder(
                animation: animation,
                builder: (context, child) => Material(
                  color: Colors.transparent,
                  elevation: lerpDouble(0, 10, animation.value)!,
                  shadowColor: context.sg.shadow,
                  borderRadius: BorderRadius.circular(SgMetrics.radius),
                  child: child,
                ),
                child: child,
              ),
              itemBuilder: (context, view) {
                final overlay = overlays[overlays.length - 1 - view];
                return ReorderableDragStartListener(
                  key: ValueKey(overlay.id),
                  index: view,
                  child: _OverlayRow(
                    overlay: overlay,
                    file: File(session!.layout.resolve(overlay.path)),
                    selected: overlay.id == selectedId,
                    onTap: () => ref
                        .read(selectionProvider.notifier)
                        .selectOverlay(overlay.id),
                    onRemove: () => controller.remove(overlay.id),
                  ),
                );
              },
            ),
          if (overlays.isNotEmpty) const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _OverlayRow extends StatelessWidget {
  const _OverlayRow({
    required this.overlay,
    required this.file,
    required this.selected,
    required this.onTap,
    required this.onRemove,
  });

  final OverlayItem overlay;
  final File file;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final interval =
        '${formatTimecode(overlay.startMs)} – '
        '${overlay.endMs == null ? 'fim' : formatTimecode(overlay.endMs!)}';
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
              // Fundo xadrez discreto deixa a transparência visível.
              Container(
                width: 36,
                height: 36,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: c.control,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: c.border, width: 0.5),
                ),
                child: Image.file(
                  file,
                  fit: BoxFit.contain,
                  cacheWidth: 72,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => Icon(
                    CupertinoIcons.exclamationmark_triangle,
                    size: 12,
                    color: c.warning,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      overlay.name.isEmpty ? 'Overlay' : overlay.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SgText.body(c),
                    ),
                    const SizedBox(height: 1),
                    Text(interval, style: SgText.caption(c)),
                  ],
                ),
              ),
              AnimatedOpacity(
                duration: SgMetrics.fast,
                opacity: hovered || selected ? 1 : 0,
                child: SgIconButton(
                  icon: CupertinoIcons.xmark_circle_fill,
                  tooltip: 'Remover overlay (Delete)',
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
