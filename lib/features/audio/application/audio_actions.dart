import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/widgets/sg_toast.dart';
import 'audio_controller.dart';

abstract final class AudioActions {
  static const _typeGroup = XTypeGroup(
    label: 'Áudio',
    extensions: ['mp3', 'wav', 'aac', 'm4a'],
  );

  static Future<void> pickAndImport(BuildContext context, WidgetRef ref) async {
    final file = await openFile(
      acceptedTypeGroups: const [_typeGroup],
      confirmButtonText: 'Usar como música',
    );
    if (file == null || !context.mounted) return;
    await importPath(context, ref, file.path);
  }

  static Future<void> importPath(
    BuildContext context,
    WidgetRef ref,
    String path,
  ) async {
    try {
      final track = await ref.read(audioControllerProvider).importFile(path);
      if (context.mounted) {
        showSgToast(
          context,
          'Música "${track.name}" adicionada.',
          kind: SgToastKind.success,
        );
      }
    } on AudioImportException catch (e) {
      if (context.mounted) {
        showSgToast(context, e.message, kind: SgToastKind.warning);
      }
    } catch (e) {
      if (context.mounted) {
        showSgToast(
          context,
          'Não foi possível adicionar a música: $e',
          kind: SgToastKind.error,
        );
      }
    }
  }
}
