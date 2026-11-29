import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/widgets/sg_toast.dart';
import '../../../core/services/project_repository.dart';
import '../presentation/project_dialogs.dart';
import 'project_providers.dart';

/// Ações de projeto compartilhadas pela barra de título, tela inicial e
/// atalhos de teclado.
abstract final class ProjectActions {
  static Future<void> newProject(BuildContext context, WidgetRef ref) async {
    final name = await askProjectName(
      context,
      title: 'Novo projeto',
      confirmLabel: 'Criar',
      icon: CupertinoIcons.plus_square,
    );
    if (name == null || !context.mounted) return;
    try {
      await ref.read(projectProvider.notifier).createProject(name);
    } catch (e) {
      if (context.mounted) {
        showSgToast(
          context,
          'Não foi possível criar o projeto: $e',
          kind: SgToastKind.error,
        );
      }
    }
  }

  static Future<void> openFromBrowser(
    BuildContext context,
    WidgetRef ref,
  ) async {
    var directory = await showProjectBrowser(context);
    if (directory == null || !context.mounted) return;
    if (isBrowseRequest(directory)) {
      directory = await getDirectoryPath(
        confirmButtonText: 'Abrir projeto',
        initialDirectory: ref.read(appPathsProvider).projectsDir,
      );
      if (directory == null || !context.mounted) return;
    }
    await openDirectory(context, ref, directory);
  }

  static Future<void> openDirectory(
    BuildContext context,
    WidgetRef ref,
    String directory,
  ) async {
    try {
      final loaded = await ref
          .read(projectProvider.notifier)
          .openProject(directory);
      if (loaded.recoveredFromBackup && context.mounted) {
        showSgToast(
          context,
          'O arquivo do projeto estava danificado e foi recuperado do backup.',
          kind: SgToastKind.warning,
          duration: const Duration(seconds: 5),
        );
      }
    } on ProjectLoadException catch (e) {
      if (context.mounted) {
        showSgToast(context, e.message, kind: SgToastKind.error);
      }
    }
  }

  static Future<void> saveCopy(BuildContext context, WidgetRef ref) async {
    final current = ref.read(projectProvider);
    if (current == null) return;
    final name = await askProjectName(
      context,
      title: 'Salvar cópia',
      confirmLabel: 'Salvar cópia',
      initial: '${current.project.name} (cópia)',
      icon: CupertinoIcons.doc_on_doc,
    );
    if (name == null || !context.mounted) return;
    try {
      final copy = await ref.read(projectProvider.notifier).saveCopy(name);
      if (copy != null && context.mounted) {
        showSgToast(
          context,
          'Cópia "${copy.project.name}" salva na biblioteca.',
          kind: SgToastKind.success,
        );
      }
    } catch (e) {
      if (context.mounted) {
        showSgToast(
          context,
          'Não foi possível salvar a cópia: $e',
          kind: SgToastKind.error,
        );
      }
    }
  }

  static Future<void> saveNow(BuildContext context, WidgetRef ref) async {
    await ref.read(projectProvider.notifier).flush();
  }

  static Future<void> revealInExplorer(String directory) async {
    if (!Platform.isWindows) return;
    // explorer.exe retorna código 1 mesmo em caso de sucesso; ignoramos.
    await Process.run('explorer.exe', [directory]);
  }
}
