import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../core/models/models.dart';
import '../../../core/timeline/timeline.dart';
import '../../../core/utils/time_format.dart';
import '../../audio/application/audio_controller.dart';
import '../../audio/presentation/waveform_view.dart';
import '../../editor/application/selection.dart';
import '../../export/application/export_controller.dart';
import '../../overlays/application/overlays_controller.dart';
import '../../preview/application/playback_controller.dart';
import '../../projects/application/project_providers.dart';

/// Timeline simplificada: régua, faixa de imagens (com transições),
/// overlays e áudio, desenhados a partir da timeline global.
class TimelinePanel extends ConsumerWidget {
  const TimelinePanel({super.key});

  static const double _labelWidth = 92;
  static const double _rulerHeight = 22;
  static const double _trackHeight = 34;

  /// Escala mínima: a timeline sempre mostra pelo menos 30 s.
  static const int _minVisibleMs = 30000;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final project = ref.watch(projectProvider.select((s) => s?.project));
    final timeline = ref.watch(timelineProvider);
    if (project == null || timeline == null) return const SizedBox.shrink();
    final maxSegment = project.export.maxSegmentDurationMs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Row(
            children: [
              Text('TIMELINE', style: SgText.sectionLabel(c)),
              const Spacer(),
              Text(
                'Duração ${formatTimecode(timeline.totalMs)}  ·  '
                'arquivos de até ${formatDurationShort(maxSegment)}'
                '${(ref.watch(splitPlanProvider)?.count ?? 0) > 1 ? '  ·  ${ref.watch(splitPlanProvider)!.count} partes' : ''}',
                style: SgText.caption(c),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final trackWidth = constraints.maxWidth - _labelWidth - 14;
              final visibleMs = math.max(_minVisibleMs, timeline.totalMs);
              final pxPerMs = trackWidth / visibleMs;
              final selectedId = ref.watch(selectedImageIdProvider);
              final playback = ref.read(playbackProvider.notifier);
              int frameAt(double dx) => msToFrames(
                ((dx - _labelWidth) / pxPerMs).round(),
                timeline.fps,
              );
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTapDown: (d) => playback.seek(frameAt(d.localPosition.dx)),
                onHorizontalDragStart: (d) =>
                    playback.seek(frameAt(d.localPosition.dx)),
                onHorizontalDragUpdate: (d) =>
                    playback.seek(frameAt(d.localPosition.dx)),
                child: Stack(
                  children: [
                    Column(
                      children: [
                        _row(
                          c,
                          '',
                          _Ruler(
                            visibleMs: visibleMs,
                            pxPerMs: pxPerMs,
                            maxSegmentMs: maxSegment,
                          ),
                          _rulerHeight,
                        ),
                        _row(
                          c,
                          'Imagens',
                          _ImageTrack(
                            timeline: timeline,
                            pxPerMs: pxPerMs,
                            selectedId: selectedId,
                            onSelect: (id) => ref
                                .read(selectionProvider.notifier)
                                .selectImage(id),
                          ),
                          _trackHeight,
                        ),
                        _row(
                          c,
                          'Overlays',
                          _OverlayTrack(
                            overlays: project.overlays,
                            totalMs: timeline.totalMs,
                            pxPerMs: pxPerMs,
                          ),
                          _trackHeight,
                        ),
                        _row(
                          c,
                          'Música',
                          _AudioTrackLane(
                            audio: project.audio,
                            totalMs: timeline.totalMs,
                            pxPerMs: pxPerMs,
                          ),
                          _trackHeight,
                        ),
                      ],
                    ),
                    // Cortes previstos entre os arquivos exportados.
                    Consumer(
                      builder: (context, ref, _) {
                        final plan = ref.watch(splitPlanProvider);
                        if (plan == null || plan.count < 2) {
                          return const SizedBox.shrink();
                        }
                        return Stack(
                          children: [
                            for (final (i, cut) in plan.cutFrames.indexed)
                              Positioned(
                                left:
                                    _labelWidth +
                                    framesToMs(cut, timeline.fps) * pxPerMs -
                                    0.5,
                                top: 0,
                                bottom: 4,
                                child: IgnorePointer(
                                  child: Tooltip(
                                    message:
                                        'Início da parte ${i + 2} de ${plan.count}',
                                    child: Container(
                                      width: 1,
                                      color: c.danger.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    // Cursor de reprodução (reconstrói sozinho a cada frame).
                    Consumer(
                      builder: (context, ref, _) {
                        final frame = ref.watch(
                          playbackProvider.select((p) => p.frame),
                        );
                        final x =
                            _labelWidth +
                            framesToMs(frame, timeline.fps) * pxPerMs;
                        return Positioned(
                          left: x - 5,
                          top: 0,
                          bottom: 4,
                          child: IgnorePointer(
                            child: SizedBox(
                              width: 11,
                              child: Column(
                                children: [
                                  Container(
                                    width: 11,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: c.accent,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(2),
                                        bottom: Radius.circular(6),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Container(
                                      width: 1.5,
                                      color: c.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _row(SgColors c, String label, Widget lane, double height) {
    return SizedBox(
      height: height + 4,
      child: Row(
        children: [
          SizedBox(
            width: _labelWidth,
            child: Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Text(label, style: SgText.caption(c)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 14, top: 2, bottom: 2),
              child: lane,
            ),
          ),
        ],
      ),
    );
  }
}

class _Ruler extends StatelessWidget {
  const _Ruler({
    required this.visibleMs,
    required this.pxPerMs,
    required this.maxSegmentMs,
  });

  final int visibleMs;
  final double pxPerMs;
  final int maxSegmentMs;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    // Escolhe um passo de rótulos que deixe ~80 px entre marcas.
    const steps = [
      1000,
      2000,
      5000,
      10000,
      15000,
      30000,
      60000,
      120000,
      300000,
    ];
    final step = steps.firstWhere(
      (s) => s * pxPerMs >= 70,
      orElse: () => steps.last,
    );
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        for (var t = 0; t <= visibleMs; t += step)
          Positioned(
            left: t * pxPerMs,
            top: 0,
            bottom: 0,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 0.5, color: c.separator),
                const SizedBox(width: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatTimecode(t).replaceAll('.0', ''),
                    style: SgText.caption(c).copyWith(fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _LaneBackground extends StatelessWidget {
  const _LaneBackground({required this.child, this.placeholder});

  final Widget child;
  final String? placeholder;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Container(
      decoration: BoxDecoration(
        color: c.panel,
        borderRadius: BorderRadius.circular(SgMetrics.radiusSmall),
      ),
      child: placeholder != null
          ? Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(placeholder!, style: SgText.caption(c)),
              ),
            )
          : child,
    );
  }
}

class _ImageTrack extends StatelessWidget {
  const _ImageTrack({
    required this.timeline,
    required this.pxPerMs,
    required this.selectedId,
    required this.onSelect,
  });

  final Timeline timeline;
  final double pxPerMs;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    if (timeline.isEmpty) {
      return const _LaneBackground(
        placeholder: 'Sem imagens',
        child: SizedBox(),
      );
    }
    double x(int frame) => framesToMs(frame, timeline.fps) * pxPerMs;
    return _LaneBackground(
      child: Stack(
        children: [
          for (final clip in timeline.clips)
            Positioned(
              left: x(clip.startFrame),
              width: math.max(2, x(clip.endFrame) - x(clip.startFrame)),
              top: 0,
              bottom: 0,
              child: GestureDetector(
                onTap: () => onSelect(clip.imageId),
                child: AnimatedContainer(
                  duration: SgMetrics.fast,
                  margin: const EdgeInsets.symmetric(horizontal: 0.5),
                  padding: const EdgeInsets.only(left: 6),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: c.trackImage.withValues(
                      alpha: clip.imageId == selectedId ? 1 : 0.75,
                    ),
                    borderRadius: BorderRadius.circular(
                      SgMetrics.radiusSmall - 1,
                    ),
                    border: clip.imageId == selectedId
                        ? Border.all(color: Colors.white, width: 1.5)
                        : null,
                  ),
                  child: Text(
                    '${clip.index + 1}',
                    style: SgText.caption(c).copyWith(color: Colors.white),
                  ),
                ),
              ),
            ),
          // Transições: faixa hachurada sobre a sobreposição.
          for (final clip in timeline.clips.where((c) => c.hasTransition))
            Positioned(
              key: ValueKey('t${clip.imageId}'),
              left: x(clip.startFrame),
              width: math.max(
                2,
                x(clip.transitionEndFrame) - x(clip.startFrame),
              ),
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.05),
                        Colors.white.withValues(alpha: 0.35),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OverlayTrack extends ConsumerWidget {
  const _OverlayTrack({
    required this.overlays,
    required this.totalMs,
    required this.pxPerMs,
  });

  final List<OverlayItem> overlays;
  final int totalMs;
  final double pxPerMs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (overlays.isEmpty) {
      return const _LaneBackground(
        placeholder: 'Sem overlays',
        child: SizedBox(),
      );
    }
    final selectedId = ref.watch(selectedOverlayIdProvider);
    return _LaneBackground(
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (final (i, o) in overlays.indexed)
            _OverlayBar(
              key: ValueKey(o.id),
              overlay: o,
              lane: i % 2,
              totalMs: totalMs,
              pxPerMs: pxPerMs,
              selected: o.id == selectedId,
            ),
        ],
      ),
    );
  }
}

enum _DragMode { move, start, end }

/// Barra de um overlay: clique seleciona, arrastar move o intervalo,
/// arrastar as bordas ajusta início e fim.
class _OverlayBar extends ConsumerStatefulWidget {
  const _OverlayBar({
    super.key,
    required this.overlay,
    required this.lane,
    required this.totalMs,
    required this.pxPerMs,
    required this.selected,
  });

  final OverlayItem overlay;
  final int lane;
  final int totalMs;
  final double pxPerMs;
  final bool selected;

  @override
  ConsumerState<_OverlayBar> createState() => _OverlayBarState();
}

class _OverlayBarState extends ConsumerState<_OverlayBar> {
  static const double _edge = 6;
  _DragMode? _mode;
  double _dragDx = 0;
  int _startMs0 = 0;
  int _endMs0 = 0;

  void _begin(_DragMode mode) {
    final o = widget.overlay;
    _mode = mode;
    _dragDx = 0;
    _startMs0 = o.startMs;
    _endMs0 = o.effectiveEndMs(widget.totalMs);
    ref.read(selectionProvider.notifier).selectOverlay(o.id, seek: false);
  }

  void _update(double dx) {
    _dragDx += dx;
    final delta = (_dragDx / widget.pxPerMs).round();
    final controller = ref.read(overlaysControllerProvider);
    final o = widget.overlay;
    switch (_mode) {
      case _DragMode.move:
        final length = _endMs0 - _startMs0;
        final start = (_startMs0 + delta).clamp(0, 1 << 31);
        controller.setInterval(
          o.id,
          startMs: start,
          // "Até o fim" continua assim enquanto a barra não se afasta do fim.
          endMs: o.endMs == null && delta <= 0 ? null : start + length,
        );
      case _DragMode.start:
        controller.setInterval(
          o.id,
          startMs: (_startMs0 + delta).clamp(0, _endMs0 - minOverlayMs),
          endMs: o.endMs,
        );
      case _DragMode.end:
        controller.setInterval(
          o.id,
          startMs: o.startMs,
          endMs: _endMs0 + delta,
        );
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final o = widget.overlay;
    final left = o.startMs * widget.pxPerMs;
    final width = math.max(
      8.0,
      (o.effectiveEndMs(widget.totalMs) - o.startMs) * widget.pxPerMs,
    );

    // Bordas só mudam o cursor; o gesto único decide o modo pelo ponto
    // onde o arraste começa.
    Widget edge({required bool active}) => MouseRegion(
      cursor: active ? SystemMouseCursors.resizeLeftRight : MouseCursor.defer,
      child: const SizedBox(width: _edge),
    );

    _DragMode modeAt(double localX) {
      if (localX <= _edge) return _DragMode.start;
      if (o.endMs != null && localX >= width - _edge) return _DragMode.end;
      return _DragMode.move;
    }

    return Positioned(
      left: left,
      width: width,
      top: 3 + widget.lane * 14.0,
      height: 12,
      child: Tooltip(
        message: o.name.isEmpty ? 'Overlay' : o.name,
        waitDuration: const Duration(milliseconds: 800),
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () =>
                ref.read(selectionProvider.notifier).selectOverlay(o.id),
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: (d) => _begin(modeAt(d.localPosition.dx)),
            onHorizontalDragUpdate: (d) => _update(d.delta.dx),
            onHorizontalDragEnd: (_) => _mode = null,
            child: AnimatedContainer(
              duration: SgMetrics.fast,
              decoration: BoxDecoration(
                color: c.trackOverlay.withValues(
                  alpha: widget.selected ? 1 : 0.75,
                ),
                borderRadius: BorderRadius.circular(3),
                border: widget.selected
                    ? Border.all(color: Colors.white, width: 1.2)
                    : null,
              ),
              child: Row(
                children: [
                  edge(active: true),
                  const Spacer(),
                  edge(active: o.endMs != null),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AudioTrackLane extends ConsumerWidget {
  const _AudioTrackLane({
    required this.audio,
    required this.totalMs,
    required this.pxPerMs,
  });

  final AudioTrack? audio;
  final int totalMs;
  final double pxPerMs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final plan = ref.watch(audioPlanProvider);
    if (audio == null || plan == null || totalMs == 0) {
      return _LaneBackground(
        placeholder: audio == null ? 'Sem música' : audio!.name,
        child: const SizedBox(),
      );
    }
    final session = ref.watch(projectProvider);
    final waveform = ref
        .watch(waveformProvider(session!.layout.resolve(audio!.path)))
        .value;
    final selected = ref.watch(audioSelectedProvider);
    return _LaneBackground(
      child: Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          onTap: () => ref.read(selectionProvider.notifier).selectAudio(),
          child: AnimatedContainer(
            duration: SgMetrics.fast,
            width: math.max(2, plan.audioEndMs * pxPerMs),
            height: double.infinity,
            decoration: BoxDecoration(
              color: c.trackAudio.withValues(alpha: selected ? 0.32 : 0.2),
              borderRadius: BorderRadius.circular(SgMetrics.radiusSmall - 1),
              border: Border.all(
                color: selected
                    ? Colors.white
                    : c.trackAudio.withValues(alpha: 0.6),
                width: selected ? 1.5 : 0.5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(SgMetrics.radiusSmall - 1),
              child: CustomPaint(
                painter: TimelineWaveformPainter(
                  waveform: waveform,
                  plan: plan,
                  pxPerMs: pxPerMs,
                  color: c.trackAudio,
                  separatorColor: Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
