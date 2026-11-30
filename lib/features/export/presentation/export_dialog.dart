import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_controls.dart';
import '../../../app/widgets/sg_dialog.dart';
import '../../../core/models/models.dart';
import '../../../core/render/ffmpeg_command_builder.dart';
import '../../../core/render/split_planner.dart';
import '../../../core/timeline/timeline.dart';
import '../../../core/utils/time_format.dart';
import '../../audio/application/audio_controller.dart';
import '../../projects/application/project_actions.dart';
import '../../projects/application/project_providers.dart';
import '../application/export_controller.dart';

Future<void> showExportDialog(BuildContext context, WidgetRef ref) {
  ref.read(exportProvider.notifier).reset();
  return showSgDialog<void>(
    context,
    barrierDismissible: false,
    builder: (_) => const _ExportDialog(),
  );
}

class _ExportDialog extends ConsumerStatefulWidget {
  const _ExportDialog();

  @override
  ConsumerState<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends ConsumerState<_ExportDialog> {
  RenderQuality _quality = RenderQuality.standard;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exportProvider);
    return switch (state) {
      ExportIdle() => _setup(context),
      ExportRunning() => _running(context, state),
      ExportDone() => _done(context, state),
      ExportFailed() => _failed(context, state),
      ExportCancelled() => _message(
        context,
        icon: CupertinoIcons.xmark_circle,
        title: 'Exportação cancelada',
        text: 'Nenhum arquivo foi gerado. Os temporários foram removidos.',
      ),
    };
  }

  // -------------------------------------------------------------------------

  Widget _setup(BuildContext context) {
    final c = context.sg;
    final session = ref.watch(projectProvider);
    final timeline = ref.watch(timelineProvider);
    final plan = ref.watch(splitPlanProvider);
    final tools = ref.watch(ffmpegToolsProvider);
    final controller = ref.read(projectProvider.notifier);
    if (session == null || timeline == null) return const SizedBox.shrink();
    final project = session.project;
    final fps = project.canvas.fps;
    final ffmpegMissing = tools.hasValue && tools.value == null;
    final canExport = plan != null && !ffmpegMissing && tools.hasValue;

    return SgDialog(
      title: 'Exportar vídeo',
      icon: CupertinoIcons.square_arrow_up,
      width: 520,
      actions: [
        SgButton(
          label: 'Cancelar',
          onPressed: () => Navigator.of(context).pop(),
        ),
        SgButton(
          label: plan == null || plan.count <= 1
              ? 'Exportar'
              : 'Exportar ${plan.count} arquivos',
          icon: CupertinoIcons.square_arrow_up,
          variant: SgButtonVariant.primary,
          onPressed: canExport
              ? () => ref.read(exportProvider.notifier).start(quality: _quality)
              : null,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _infoRow(
            c,
            'Formato',
            'MP4 · H.264 · AAC · ${project.canvas.width}×${project.canvas.height} · $fps fps',
          ),
          _infoRow(c, 'Duração', formatTimecode(timeline.totalMs)),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 130,
                child: Text('Máximo por arquivo', style: SgText.secondary(c)),
              ),
              SizedBox(
                width: 150,
                child: SgNumberStepper(
                  value: project.export.maxSegmentDurationMs ~/ 1000,
                  min: ExportSettings.minSegmentMs ~/ 1000,
                  max: ExportSettings.maxSegmentMs ~/ 1000,
                  step: 5,
                  suffix: 's',
                  onChanged: (v) => controller.update(
                    (p) => p.copyWith(
                      export: p.export.copyWith(maxSegmentDurationMs: v * 1000),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              SizedBox(
                width: 130,
                child: Text('Qualidade', style: SgText.secondary(c)),
              ),
              Expanded(
                child: SgSegmentedControl<RenderQuality>(
                  segments: {for (final q in RenderQuality.values) q: q.label},
                  selected: _quality,
                  onChanged: (q) => setState(() => _quality = q),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (plan != null) _PartsPreview(plan: plan, fps: fps),
          if (plan == null)
            Text('Adicione imagens para exportar.', style: SgText.caption(c)),
          const SizedBox(height: 12),
          if (ffmpegMissing)
            _warning(
              c,
              'FFmpeg não encontrado. Instale-o ou use a versão do '
              'aplicativo que já o inclui.',
            )
          else
            Text(
              'Destino: ${p.join(p.basename(session.directory), 'output')}  ·  '
              'uma pasta nova por exportação',
              style: SgText.caption(c),
            ),
        ],
      ),
    );
  }

  Widget _running(BuildContext context, ExportRunning state) {
    final c = context.sg;
    final pr = state.progress;
    final remaining = pr.remaining;
    return SgDialog(
      title: 'Exportando…',
      icon: CupertinoIcons.square_arrow_up,
      width: 460,
      actions: [
        SgButton(
          label: state.cancelling ? 'Cancelando…' : 'Cancelar',
          onPressed: state.cancelling
              ? null
              : () => ref.read(exportProvider.notifier).cancel(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(pr.stage.label, style: SgText.headline(c))),
              Text('${(pr.fraction * 100).floor()}%', style: SgText.mono(c)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: pr.fraction),
              duration: const Duration(milliseconds: 250),
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 6,
                backgroundColor: c.control,
                valueColor: AlwaysStoppedAnimation(c.accent),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            [
              if (pr.frame != null && pr.totalFrames != null)
                'Frame ${pr.frame} de ${pr.totalFrames}',
              'Tempo ${_clock(pr.elapsed)}',
              if (remaining != null) 'restante ≈ ${_clock(remaining)}',
            ].join('  ·  '),
            style: SgText.caption(c),
          ),
          const SizedBox(height: 6),
          Text(
            'Você pode continuar usando o computador; o FFmpeg trabalha em '
            'segundo plano.',
            style: SgText.caption(c),
          ),
        ],
      ),
    );
  }

  Widget _done(BuildContext context, ExportDone state) {
    final c = context.sg;
    final r = state.result;
    final fps = ref.read(projectProvider)?.project.canvas.fps ?? 30;
    return SgDialog(
      title: r.files.length == 1
          ? 'Vídeo exportado'
          : '${r.files.length} vídeos exportados',
      icon: CupertinoIcons.checkmark_circle_fill,
      width: 520,
      actions: [
        SgButton(
          label: 'Mostrar no Explorer',
          icon: CupertinoIcons.folder,
          onPressed: () => ProjectActions.revealInExplorer(r.folder),
        ),
        SgButton(
          label: 'Concluído',
          variant: SgButtonVariant.primary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, file) in r.files.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(CupertinoIcons.film, size: 15, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      p.basename(file),
                      overflow: TextOverflow.ellipsis,
                      style: SgText.body(c),
                    ),
                  ),
                  Text(
                    formatTimecode(framesToMs(r.split.segments[i].frames, fps)),
                    style: SgText.mono(c),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Text(
            'Concluído em ${_clock(r.elapsed)}. Arquivos verificados '
            '(frames e formato) e prontos para os Stories.',
            style: SgText.caption(c),
          ),
          const SizedBox(height: 4),
          Text(r.folder, style: SgText.caption(c)),
        ],
      ),
    );
  }

  Widget _failed(BuildContext context, ExportFailed state) {
    final c = context.sg;
    return SgDialog(
      title: 'Não foi possível exportar',
      icon: CupertinoIcons.exclamationmark_triangle_fill,
      width: 520,
      actions: [
        SgButton(label: 'Fechar', onPressed: () => Navigator.of(context).pop()),
        SgButton(
          label: 'Tentar de novo',
          variant: SgButtonVariant.primary,
          onPressed: () => ref.read(exportProvider.notifier).reset(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(state.message, style: SgText.body(c)),
          if (state.details != null) ...[
            const SizedBox(height: 10),
            Container(
              constraints: const BoxConstraints(maxHeight: 160),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.panel,
                borderRadius: BorderRadius.circular(SgMetrics.radius),
                border: Border.all(color: c.border, width: 0.5),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  state.details!,
                  style: SgText.caption(c).copyWith(fontFamily: 'Consolas'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _message(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String text,
  }) {
    return SgDialog(
      title: title,
      icon: icon,
      actions: [
        SgButton(label: 'Fechar', onPressed: () => Navigator.of(context).pop()),
      ],
      child: Text(text, style: SgText.body(context.sg)),
    );
  }

  Widget _infoRow(SgColors c, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(width: 130, child: Text(label, style: SgText.secondary(c))),
        Expanded(child: Text(value, style: SgText.body(c))),
      ],
    ),
  );

  Widget _warning(SgColors c, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        CupertinoIcons.exclamationmark_triangle_fill,
        size: 14,
        color: c.warning,
      ),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: SgText.caption(c))),
    ],
  );

  static String _clock(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

/// Barra proporcional com as partes previstas e o tipo de cada corte.
class _PartsPreview extends StatelessWidget {
  const _PartsPreview({required this.plan, required this.fps});

  final SplitPlan plan;
  final int fps;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final total = plan.segments.last.endFrame;
    final colors = [c.accent, c.trackImage];
    final midCuts = plan.cutKinds
        .where((k) => k != CutKind.betweenImages)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          plan.count == 1 ? '1 arquivo' : '${plan.count} arquivos',
          style: SgText.secondary(c),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 26,
            child: Row(
              children: [
                for (final (i, seg) in plan.segments.indexed)
                  Expanded(
                    flex: seg.frames * 1000 ~/ total,
                    child: Container(
                      margin: EdgeInsets.only(
                        right: i == plan.count - 1 ? 0 : 2,
                      ),
                      color: colors[i % 2].withValues(alpha: 0.85),
                      alignment: Alignment.center,
                      child: Text(
                        formatTimecode(framesToMs(seg.frames, fps)),
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: SgText.caption(c).copyWith(color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          plan.count == 1
              ? 'O vídeo cabe em um único arquivo.'
              : midCuts == 0
              ? 'Todos os cortes acontecem entre imagens, fora das transições. '
                    'Música e overlays continuam entre as partes.'
              : '$midCuts corte(s) no meio de uma imagem por falta de troca '
                    'dentro do limite. Música e overlays continuam entre as partes.',
          style: SgText.caption(c).copyWith(height: 1.4),
        ),
      ],
    );
  }
}
