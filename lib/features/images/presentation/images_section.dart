import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/utils/time_format.dart';
import '../../projects/application/project_providers.dart';

/// Lista de imagens principais na barra lateral.
///
/// Fase 1: exibe as imagens do projeto. Importação e reordenação chegam
/// na Fase 2.
class ImagesSection extends ConsumerWidget {
  const ImagesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(projectProvider);
    final images = session?.project.images ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SgSectionHeader(
          label: images.isEmpty ? 'Imagens' : 'Imagens · ${images.length}',
          trailing: const SgIconButton(
            icon: CupertinoIcons.plus,
            tooltip: 'Adicionar imagens (disponível na Fase 2)',
            size: 22,
            iconSize: 13,
          ),
        ),
        if (images.isEmpty)
          const SgEmptyState(
            icon: CupertinoIcons.photo_on_rectangle,
            title: 'Nenhuma imagem',
            message: 'JPG, PNG ou WebP',
            compact: true,
          )
        else
          for (var i = 0; i < images.length; i++)
            _ImageRow(
              index: i,
              file: File(session!.layout.resolve(images[i].path)),
              name: p.basename(images[i].path),
              duration: formatDurationShort(images[i].durationMs),
            ),
        if (images.isNotEmpty) const SizedBox(height: 4),
      ],
    );
  }
}

class _ImageRow extends StatelessWidget {
  const _ImageRow({
    required this.index,
    required this.file,
    required this.name,
    required this.duration,
  });

  final int index;
  final File file;
  final String name;
  final String duration;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              child: Text('${index + 1}', style: SgText.caption(c)),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: 27,
                height: 48,
                child: Image.file(
                  file,
                  fit: BoxFit.cover,
                  cacheWidth: 64,
                  errorBuilder: (_, _, _) => Container(
                    color: c.control,
                    child: Icon(
                      CupertinoIcons.exclamationmark_triangle,
                      size: 12,
                      color: c.warning,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SgText.body(c),
                  ),
                  Text(duration, style: SgText.caption(c)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
