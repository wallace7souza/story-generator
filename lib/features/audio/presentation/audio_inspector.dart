import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_controls.dart';
import '../../../app/widgets/sg_inputs.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/audio/audio_plan.dart';
import '../../../core/utils/time_format.dart';
import '../../projects/application/project_providers.dart';
import '../application/audio_actions.dart';
import '../application/audio_controller.dart';
import 'waveform_view.dart';

/// Propriedades da música.
class AudioInspector extends ConsumerWidget {
  const AudioInspector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final session = ref.watch(projectProvider);
    final audio = session?.project.audio;
    if (session == null || audio == null) return const SizedBox.shrink();
    final plan = ref.watch(audioPlanProvider);
    final controller = ref.read(audioControllerProvider);
    final duration = audio.sourceDurationMs ?? 0;
    final absPath = session.layout.resolve(audio.path);
    final waveform = ref.watch(waveformProvider(absPath)).value;
    final segStart = plan?.segmentStartMs ?? audio.startOffsetMs;
    final segEnd = plan?.segmentEndMs ?? (audio.endOffsetMs ?? duration);

    Widget switchRow(String label, bool value, ValueChanged<bool> onChanged) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Row(
            children: [
              Expanded(child: Text(label, style: SgText.body(c))),
              Transform.scale(
                scale: 0.7,
                alignment: Alignment.centerRight,
                child: CupertinoSwitch(
                  value: value,
                  activeTrackColor: c.accent,
                  onChanged: onChanged,
                ),
              ),
            ],
          ),
        );

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        // Cabeçalho
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [c.trackAudio, c.trackAudio.withValues(alpha: 0.6)],
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  CupertinoIcons.music_note,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SgTextField(
                      key: ValueKey('audio-name-${audio.id}'),
                      initialValue: audio.name,
                      placeholder: 'Nome da música',
                      onChanged: (v) =>
                          controller.update((a) => a.copyWith(name: v)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${formatTimecode(duration)}  ·  '
                      '${p.extension(audio.path).replaceFirst('.', '').toUpperCase()}',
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

        // Trecho
        const SgSectionHeader(label: 'Trecho da música'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: LayoutBuilder(
            builder: (context, constraints) => GestureDetector(
              onTapDown: duration <= 0
                  ? null
                  : (d) => controller.setSegment(
                      startMs:
                          (d.localPosition.dx / constraints.maxWidth * duration)
                              .round(),
                      endMs: audio.endOffsetMs,
                    ),
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: c.panel,
                  borderRadius: BorderRadius.circular(SgMetrics.radius),
                  border: Border.all(color: c.border, width: 0.5),
                ),
                child: CustomPaint(
                  size: Size.infinite,
                  painter: SourceWaveformPainter(
                    waveform: waveform,
                    durationMs: duration,
                    segmentStartMs: segStart,
                    segmentEndMs: segEnd,
                    activeColor: c.trackAudio,
                    inactiveColor: c.textTertiary.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
          child: Text(
            waveform == null
                ? 'Clique para definir o início do trecho.'
                : 'Clique na onda para definir o início do trecho.',
            style: SgText.caption(c),
          ),
        ),
        SgPropertyRow(
          label: 'Início',
          child: SgNumberField(
            value: audio.startOffsetMs / 1000,
            min: 0,
            max: duration / 1000,
            step: 0.5,
            decimals: 1,
            suffix: 's',
            onChanged: (s) => controller.setSegment(
              startMs: (s * 1000).round(),
              endMs: audio.endOffsetMs,
            ),
          ),
        ),
        SgPropertyRow(
          label: 'Fim',
          child: SgNumberField(
            value: segEnd / 1000,
            min: 0,
            max: duration / 1000,
            step: 0.5,
            decimals: 1,
            suffix: 's',
            enabled: audio.endOffsetMs != null,
            onChanged: (s) => controller.setSegment(
              startMs: audio.startOffsetMs,
              endMs: (s * 1000).round(),
            ),
          ),
        ),
        switchRow(
          'Até o fim do arquivo',
          audio.endOffsetMs == null,
          (v) => controller.setSegment(
            startMs: audio.startOffsetMs,
            endMs: v ? null : duration,
          ),
        ),
        const SizedBox(height: 6),
        const SgDivider(indent: 14),

        // Volume e fades
        const SgSectionHeader(label: 'Volume e fades'),
        SgPropertyRow(
          label: 'Volume',
          child: Row(
            children: [
              Expanded(
                child: SgSlider(
                  value: audio.volume,
                  max: 2,
                  onChanged: (v) =>
                      controller.update((a) => a.copyWith(volume: v)),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 70,
                child: SgNumberField(
                  value: audio.volume * 100,
                  min: 0,
                  max: 200,
                  step: 5,
                  suffix: '%',
                  onChanged: (v) =>
                      controller.update((a) => a.copyWith(volume: v / 100)),
                ),
              ),
            ],
          ),
        ),
        if (audio.volume > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(110, 0, 14, 4),
            child: Text(
              'Acima de 100% vale no vídeo final; o preview toca no máximo a 100%.',
              style: SgText.caption(c),
            ),
          ),
        SgPropertyRow(
          label: 'Fade-in',
          child: SgNumberField(
            value: audio.fadeInMs / 1000,
            min: 0,
            max: 30,
            step: 0.5,
            decimals: 1,
            suffix: 's',
            onChanged: (s) => controller.update(
              (a) => a.copyWith(fadeInMs: (s * 1000).round()),
            ),
          ),
        ),
        SgPropertyRow(
          label: 'Fade-out',
          child: SgNumberField(
            value: audio.fadeOutMs / 1000,
            min: 0,
            max: 30,
            step: 0.5,
            decimals: 1,
            suffix: 's',
            onChanged: (s) => controller.update(
              (a) => a.copyWith(fadeOutMs: (s * 1000).round()),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const SgDivider(indent: 14),

        // Duração
        const SgSectionHeader(label: 'Duração'),
        switchRow(
          'Repetir automaticamente',
          audio.loop,
          (v) => controller.update((a) => a.copyWith(loop: v)),
        ),
        switchRow(
          'Terminar junto com o vídeo',
          audio.trimToProject,
          (v) => controller.update((a) => a.copyWith(trimToProject: v)),
        ),
        if (plan != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
            child: _PlanSummary(plan: plan),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          child: Row(
            children: [
              SgButton(
                label: 'Trocar música…',
                icon: CupertinoIcons.arrow_2_squarepath,
                onPressed: () => AudioActions.pickAndImport(context, ref),
              ),
              const SizedBox(width: 8),
              SgButton(
                label: 'Remover',
                icon: CupertinoIcons.trash,
                variant: SgButtonVariant.plain,
                onPressed: controller.remove,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Explica em linguagem simples o que vai acontecer com a música.
class _PlanSummary extends StatelessWidget {
  const _PlanSummary({required this.plan});

  final AudioPlan plan;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final lines = <String>[
      if (plan.projectTotalMs == 0)
        'Adicione imagens para ver como a música se encaixa no vídeo.'
      else ...[
        'Trecho de ${formatDurationShort(plan.segmentLengthMs)}'
            '${plan.repetitions > 1 ? ', tocado ${plan.repetitions}×' : ''}; '
            'a música toca de 0:00 a ${formatTimecode(plan.audioEndMs)} '
            'de um vídeo de ${formatTimecode(plan.projectTotalMs)}.',
        if (plan.trailingSilenceMs > 0)
          'Os últimos ${formatDurationShort(plan.trailingSilenceMs)} ficam em silêncio.',
        if (plan.cutBeforeFadeEnds)
          'A música é cortada no fim do vídeo antes do fade-out terminar. '
              'Ative "Terminar junto com o vídeo" para um final suave.',
        'A música segue contínua entre as partes, quando o vídeo é dividido.',
      ],
    ];
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.panel,
        borderRadius: BorderRadius.circular(SgMetrics.radius),
        border: Border.all(color: c.border, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(line, style: SgText.caption(c).copyWith(height: 1.4)),
            ),
        ],
      ),
    );
  }
}
