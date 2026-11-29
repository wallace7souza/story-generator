import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/utils/time_format.dart';
import '../../projects/application/project_providers.dart';

/// Lista de overlays na barra lateral (edição na Fase 3).
class OverlaysSection extends ConsumerWidget {
  const OverlaysSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final overlays =
        ref.watch(projectProvider.select((s) => s?.project.overlays)) ??
        const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SgSectionHeader(
          label: 'Overlays',
          trailing: SgIconButton(
            icon: CupertinoIcons.plus,
            tooltip: 'Adicionar overlay (disponível na Fase 3)',
            size: 22,
            iconSize: 13,
          ),
        ),
        if (overlays.isEmpty)
          const SgEmptyState(
            icon: CupertinoIcons.square_stack_3d_up,
            title: 'Nenhum overlay',
            message: 'Logotipos, selos e molduras',
            compact: true,
          )
        else
          for (final o in overlays)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.square_on_square,
                    size: 14,
                    color: c.trackOverlay,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      o.name.isEmpty ? o.path.split('/').last : o.name,
                      overflow: TextOverflow.ellipsis,
                      style: SgText.body(c),
                    ),
                  ),
                  Text(
                    '${formatTimecode(o.startMs)}–${o.endMs == null ? 'fim' : formatTimecode(o.endMs!)}',
                    style: SgText.caption(c),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
