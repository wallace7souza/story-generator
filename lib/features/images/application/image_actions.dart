import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/widgets/sg_toast.dart';
import '../../../core/services/asset_importer.dart';
import 'images_controller.dart';

/// Ações de importação com feedback visual.
abstract final class ImageActions {
  static const _typeGroup = XTypeGroup(
    label: 'Imagens',
    extensions: ['jpg', 'jpeg', 'png', 'webp'],
  );

  static Future<void> pickAndImport(BuildContext context, WidgetRef ref) async {
    final files = await openFiles(
      acceptedTypeGroups: const [_typeGroup],
      confirmButtonText: 'Adicionar',
    );
    if (files.isEmpty || !context.mounted) return;
    await importPaths(context, ref, [for (final f in files) f.path]);
  }

  static Future<void> importPaths(
    BuildContext context,
    WidgetRef ref,
    List<String> paths,
  ) async {
    final result = await ref.read(imagesControllerProvider).importFiles(paths);
    if (!context.mounted) return;
    if (result.rejected.isNotEmpty) {
      final names = result.rejected.take(3).join(', ');
      final more = result.rejected.length > 3
          ? ' e mais ${result.rejected.length - 3}'
          : '';
      final formats = AssetKind.image.extensions
          .map((e) => e.substring(1).toUpperCase())
          .join(', ');
      showSgToast(
        context,
        result.added.isEmpty
            ? 'Nenhuma imagem adicionada. Use $formats ($names$more).'
            : '${result.added.length} adicionada(s); ignoradas: $names$more.',
        kind: SgToastKind.warning,
        duration: const Duration(seconds: 5),
      );
    }
  }
}
