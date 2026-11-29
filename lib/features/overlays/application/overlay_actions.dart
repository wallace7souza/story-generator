import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/widgets/sg_toast.dart';
import 'overlays_controller.dart';

abstract final class OverlayActions {
  static const _typeGroup = XTypeGroup(
    label: 'Overlays',
    extensions: ['png', 'jpg', 'jpeg', 'webp'],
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
    final result = await ref
        .read(overlaysControllerProvider)
        .importFiles(paths);
    if (!context.mounted || result.rejected.isEmpty) return;
    final names = result.rejected.take(3).join(', ');
    showSgToast(
      context,
      result.added.isEmpty
          ? 'Nenhum overlay adicionado. Use PNG, JPG ou WebP ($names).'
          : '${result.added.length} adicionado(s); ignorados: $names.',
      kind: SgToastKind.warning,
      duration: const Duration(seconds: 5),
    );
  }
}
