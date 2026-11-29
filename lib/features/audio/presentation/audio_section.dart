import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_interactive.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/utils/time_format.dart';
import '../../editor/application/selection.dart';
import '../../projects/application/project_providers.dart';
import '../application/audio_actions.dart';
import '../application/audio_controller.dart';

/// Música do projeto na barra lateral.
class AudioSection extends ConsumerWidget {
  const AudioSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final audio = ref.watch(projectProvider.select((s) => s?.project.audio));
    final selected = ref.watch(audioSelectedProvider);
    final plan = ref.watch(audioPlanProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SgSectionHeader(
          label: 'Música',
          trailing: SgIconButton(
            icon: audio == null
                ? CupertinoIcons.plus
                : CupertinoIcons.arrow_2_squarepath,
            tooltip: audio == null ? 'Adicionar música' : 'Trocar música',
            size: 22,
            iconSize: 13,
            onPressed: () => AudioActions.pickAndImport(context, ref),
          ),
        ),
        if (audio == null)
          const SgEmptyState(
            icon: CupertinoIcons.music_note_2,
            title: 'Sem música',
            message: 'MP3, WAV, AAC ou M4A · arraste para cá',
            compact: true,
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: SgInteractive(
              onTap: () => ref.read(selectionProvider.notifier).selectAudio(),
              builder: (context, hovered, pressed) => AnimatedContainer(
                duration: SgMetrics.fast,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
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
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            c.trackAudio,
                            c.trackAudio.withValues(alpha: 0.6),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Icon(
                        CupertinoIcons.music_note,
                        size: 17,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            audio.name.isEmpty ? 'Música' : audio.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SgText.body(c),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            [
                              if (audio.sourceDurationMs != null)
                                formatTimecode(audio.sourceDurationMs!),
                              if (plan != null && plan.repetitions > 1)
                                'repete ${plan.repetitions}×',
                              '${(audio.volume * 100).round()}%',
                            ].join('  ·  '),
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
                        tooltip: 'Remover música (Delete)',
                        size: 22,
                        iconSize: 14,
                        onPressed: hovered || selected
                            ? ref.read(audioControllerProvider).remove
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
