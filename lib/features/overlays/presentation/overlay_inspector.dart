import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_controls.dart';
import '../../../app/widgets/sg_inputs.dart';
import '../../../app/widgets/sg_interactive.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/models/models.dart';
import '../../../core/timeline/timeline.dart';
import '../../../core/utils/time_format.dart';
import '../../preview/application/playback_controller.dart';
import '../../projects/application/project_providers.dart';
import '../application/overlays_controller.dart';

/// Propriedades do overlay selecionado.
class OverlayInspector extends ConsumerStatefulWidget {
  const OverlayInspector({super.key, required this.overlayId});

  final String overlayId;

  @override
  ConsumerState<OverlayInspector> createState() => _OverlayInspectorState();
}

class _OverlayInspectorState extends ConsumerState<OverlayInspector> {
  /// Trava de proporção ao editar largura/altura (só na interface).
  bool _lockAspect = true;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final session = ref.watch(projectProvider);
    final timeline = ref.watch(timelineProvider);
    if (session == null) return const SizedBox.shrink();
    final project = session.project;
    final overlays = project.overlays;
    final index = overlays.indexWhere((o) => o.id == widget.overlayId);
    if (index < 0) return const SizedBox.shrink();
    final overlay = overlays[index];
    final controller = ref.read(overlaysControllerProvider);
    final totalMs = timeline?.totalMs ?? 0;
    final fps = project.canvas.fps;
    final canvas = project.canvas;
    void update(OverlayItem Function(OverlayItem) change) =>
        controller.updateOverlay(overlay.id, change);
    int cursorMs() => framesToMs(ref.read(playbackProvider).frame, fps);

    final untilEnd = overlay.endMs == null;
    final endMs = overlay.effectiveEndMs(totalMs);
    final beyondEnd = totalMs > 0 && overlay.startMs >= totalMs;

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        // Cabeçalho
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: c.control,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: c.border, width: 0.5),
                ),
                child: Image.file(
                  File(session.layout.resolve(overlay.path)),
                  fit: BoxFit.contain,
                  cacheWidth: 104,
                  gaplessPlayback: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SgTextField(
                      key: ValueKey('name-${overlay.id}'),
                      initialValue: overlay.name,
                      placeholder: 'Nome do overlay',
                      onChanged: (v) => update((o) => o.copyWith(name: v)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Camada ${index + 1} de ${overlays.length}'
                      '${index == overlays.length - 1 ? ' · no topo' : ''}',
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

        // Intervalo
        const SgSectionHeader(label: 'Exibição na timeline'),
        SgPropertyRow(
          label: 'Início',
          child: Row(
            children: [
              Expanded(
                child: SgNumberField(
                  value: overlay.startMs / 1000,
                  min: 0,
                  step: 0.5,
                  decimals: 1,
                  suffix: 's',
                  onChanged: (s) => controller.setInterval(
                    overlay.id,
                    startMs: (s * 1000).round(),
                    endMs: overlay.endMs,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              SgIconButton(
                icon: CupertinoIcons.scope,
                tooltip: 'Começar na posição do cursor',
                onPressed: () => controller.setInterval(
                  overlay.id,
                  startMs: cursorMs(),
                  endMs: overlay.endMs,
                ),
              ),
            ],
          ),
        ),
        SgPropertyRow(
          label: 'Fim',
          child: Row(
            children: [
              Expanded(
                child: SgNumberField(
                  value: endMs / 1000,
                  min: 0,
                  step: 0.5,
                  decimals: 1,
                  suffix: 's',
                  enabled: !untilEnd,
                  onChanged: (s) => controller.setInterval(
                    overlay.id,
                    startMs: overlay.startMs,
                    endMs: (s * 1000).round(),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              SgIconButton(
                icon: CupertinoIcons.scope,
                tooltip: 'Terminar na posição do cursor',
                onPressed: () => controller.setInterval(
                  overlay.id,
                  startMs: overlay.startMs,
                  endMs: cursorMs(),
                ),
              ),
            ],
          ),
        ),
        SgPropertyRow(
          label: '',
          child: Row(
            children: [
              Transform.scale(
                scale: 0.7,
                alignment: Alignment.centerLeft,
                child: CupertinoSwitch(
                  value: untilEnd,
                  activeTrackColor: c.accent,
                  onChanged: (v) => controller.setInterval(
                    overlay.id,
                    startMs: overlay.startMs,
                    endMs: v
                        ? null
                        : (totalMs > overlay.startMs
                              ? totalMs
                              : overlay.startMs + 5000),
                  ),
                ),
              ),
              Expanded(
                child: Text('Até o fim do vídeo', style: SgText.secondary(c)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
          child: Row(
            children: [
              if (beyondEnd) ...[
                Icon(
                  CupertinoIcons.exclamationmark_triangle_fill,
                  size: 12,
                  color: c.warning,
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  beyondEnd
                      ? 'Começa depois do fim do vídeo (${formatTimecode(totalMs)}) e não aparecerá.'
                      : 'Visível por ${formatDurationShort(endMs - overlay.startMs)} '
                            '(${formatTimecode(overlay.startMs)} – ${formatTimecode(endMs)}). '
                            'Os tempos valem para o vídeo inteiro, mesmo dividido em partes.',
                  style: SgText.caption(c).copyWith(height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SgDivider(indent: 14),

        // Aparência
        const SgSectionHeader(label: 'Aparência'),
        SgPropertyRow(
          label: 'Opacidade',
          child: Row(
            children: [
              Expanded(
                child: SgSlider(
                  value: overlay.opacity,
                  onChanged: (v) => update((o) => o.copyWith(opacity: v)),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 70,
                child: SgNumberField(
                  value: overlay.opacity * 100,
                  min: 0,
                  max: 100,
                  step: 5,
                  suffix: '%',
                  onChanged: (v) => update((o) => o.copyWith(opacity: v / 100)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        const SgDivider(indent: 14),

        // Tamanho e posição
        SgSectionHeader(
          label: 'Tamanho e posição',
          trailing: SgIconButton(
            icon: CupertinoIcons.arrow_counterclockwise,
            tooltip: 'Centralizar e zoom 100%',
            size: 22,
            iconSize: 13,
            onPressed: () => update(
              (o) => o.copyWith(
                zoom: 1,
                x: canvas.width / 2,
                y: canvas.height / 2,
              ),
            ),
          ),
        ),
        SgPropertyRow(
          label: 'Tamanho',
          child: Row(
            children: [
              Expanded(
                child: SgNumberField(
                  value: overlay.width,
                  min: 8,
                  max: 8000,
                  step: 10,
                  suffix: 'L',
                  onChanged: (w) => update(
                    (o) => o.copyWith(
                      width: w,
                      height: _lockAspect ? w * o.height / o.width : null,
                    ),
                  ),
                ),
              ),
              SgIconButton(
                icon: _lockAspect
                    ? CupertinoIcons.lock_fill
                    : CupertinoIcons.lock_open,
                tooltip: _lockAspect ? 'Proporção travada' : 'Proporção livre',
                active: _lockAspect,
                onPressed: () => setState(() => _lockAspect = !_lockAspect),
              ),
              Expanded(
                child: SgNumberField(
                  value: overlay.height,
                  min: 8,
                  max: 8000,
                  step: 10,
                  suffix: 'A',
                  onChanged: (h) => update(
                    (o) => o.copyWith(
                      height: h,
                      width: _lockAspect ? h * o.width / o.height : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SgPropertyRow(
          label: 'Zoom',
          child: Row(
            children: [
              Expanded(
                child: SgSlider(
                  value: overlay.zoom,
                  min: 0.1,
                  max: 4,
                  onChanged: (z) => update((o) => o.copyWith(zoom: z)),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 70,
                child: SgNumberField(
                  value: overlay.zoom * 100,
                  min: 10,
                  max: 1000,
                  step: 5,
                  suffix: '%',
                  onChanged: (v) => update((o) => o.copyWith(zoom: v / 100)),
                ),
              ),
            ],
          ),
        ),
        SgPropertyRow(
          label: 'Centro',
          child: Row(
            children: [
              Expanded(
                child: SgNumberField(
                  value: overlay.x,
                  step: 10,
                  suffix: 'X',
                  onChanged: (v) => update((o) => o.copyWith(x: v)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SgNumberField(
                  value: overlay.y,
                  step: 10,
                  suffix: 'Y',
                  onChanged: (v) => update((o) => o.copyWith(y: v)),
                ),
              ),
            ],
          ),
        ),
        SgPropertyRow(
          label: 'Alinhar',
          child: Align(
            alignment: Alignment.centerLeft,
            child: _AlignGrid(
              onAlign: (ax, ay) => update((o) {
                // Margem de 6% da largura, como uma área segura simples.
                final margin = canvas.width * 0.06;
                final w = o.width * o.zoom;
                final h = o.height * o.zoom;
                double pos(int a, double size, double extent) => switch (a) {
                  -1 => margin + size / 2,
                  1 => extent - margin - size / 2,
                  _ => extent / 2,
                };
                return o.copyWith(
                  x: pos(ax, w, canvas.width.toDouble()),
                  y: pos(ay, h, canvas.height.toDouble()),
                );
              }),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Text(
            'Dica: no preview, arraste o overlay para posicionar e use a roda '
            'do mouse para o zoom. Na timeline, arraste a barra para mudar o '
            'intervalo ou as bordas para ajustar início e fim.',
            style: SgText.caption(c).copyWith(height: 1.4),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SgButton(
              label: 'Remover overlay',
              icon: CupertinoIcons.trash,
              variant: SgButtonVariant.plain,
              onPressed: () => controller.remove(overlay.id),
            ),
          ),
        ),
      ],
    );
  }
}

/// Grade 3×3 de alinhamento rápido (cantos, bordas e centro).
class _AlignGrid extends StatelessWidget {
  const _AlignGrid({required this.onAlign});

  final void Function(int ax, int ay) onAlign;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.control,
        borderRadius: BorderRadius.circular(SgMetrics.radiusSmall),
        border: Border.all(color: c.border, width: 0.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final ay in [-1, 0, 1])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final ax in [-1, 0, 1])
                  SgInteractive(
                    onTap: () => onAlign(ax, ay),
                    builder: (context, hovered, pressed) => Tooltip(
                      message: _label(ax, ay),
                      child: Container(
                        width: 22,
                        height: 22,
                        margin: const EdgeInsets.all(1),
                        decoration: BoxDecoration(
                          color: pressed
                              ? c.accent
                              : hovered
                              ? c.controlHover
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Center(
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: pressed ? Colors.white : c.textSecondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static String _label(int ax, int ay) {
    const v = {-1: 'Topo', 0: 'Meio', 1: 'Base'};
    const h = {-1: 'esquerda', 0: 'centro', 1: 'direita'};
    return '${v[ay]} · ${h[ax]}';
  }
}
