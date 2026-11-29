import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../projects/application/project_providers.dart';

/// Trilha musical na barra lateral (configuração na Fase 4).
class AudioSection extends ConsumerWidget {
  const AudioSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final audio = ref.watch(projectProvider.select((s) => s?.project.audio));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SgSectionHeader(
          label: 'Música',
          trailing: SgIconButton(
            icon: CupertinoIcons.plus,
            tooltip: 'Adicionar música (disponível na Fase 4)',
            size: 22,
            iconSize: 13,
          ),
        ),
        if (audio == null)
          const SgEmptyState(
            icon: CupertinoIcons.music_note_2,
            title: 'Sem música',
            message: 'MP3, WAV, AAC ou M4A',
            compact: true,
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            child: Row(
              children: [
                Icon(CupertinoIcons.music_note, size: 14, color: c.trackAudio),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    audio.name.isEmpty
                        ? audio.path.split('/').last
                        : audio.name,
                    overflow: TextOverflow.ellipsis,
                    style: SgText.body(c),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
