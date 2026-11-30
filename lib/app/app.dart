import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../core/models/models.dart';
import '../core/services/autosave_service.dart';
import '../features/editor/presentation/editor_screen.dart';
import '../features/export/application/export_controller.dart';
import '../features/export/presentation/export_dialog.dart';
import '../features/projects/application/project_actions.dart';
import '../features/projects/application/project_providers.dart';
import '../features/projects/presentation/welcome_screen.dart';
import '../features/settings/presentation/settings_dialog.dart';
import 'theme/sg_theme.dart';
import 'widgets/app_glyph.dart';
import 'widgets/sg_button.dart';
import 'widgets/sg_shortcuts.dart';
import 'widgets/sg_toast.dart';
import 'window/app_window.dart';
import 'window/title_bar.dart';

class StoryGeneratorApp extends ConsumerStatefulWidget {
  const StoryGeneratorApp({super.key});

  @override
  ConsumerState<StoryGeneratorApp> createState() => _StoryGeneratorAppState();
}

class _StoryGeneratorAppState extends ConsumerState<StoryGeneratorApp>
    with WindowListener {
  Brightness? _appliedBrightness;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  /// Garante que alterações pendentes sejam gravadas antes de fechar.
  @override
  Future<void> onWindowClose() async {
    try {
      // Um render em andamento é cancelado e seus temporários removidos.
      await ref.read(exportProvider.notifier).cancel();
      await ref.read(projectProvider.notifier).flush();
    } finally {
      await windowManager.destroy();
    }
  }

  Brightness _brightness(AppThemePreference pref, Brightness platform) =>
      switch (pref) {
        AppThemePreference.dark => Brightness.dark,
        AppThemePreference.light => Brightness.light,
        AppThemePreference.system => platform,
      };

  @override
  Widget build(BuildContext context) {
    final pref = ref.watch(settingsProvider.select((s) => s.theme));
    final platform = MediaQuery.platformBrightnessOf(context);
    final brightness = _brightness(pref, platform);
    if (_appliedBrightness != brightness) {
      _appliedBrightness = brightness;
      unawaited(AppWindow.setDark(brightness == Brightness.dark));
    }
    final translucent = AppWindow.micaEnabled;
    final colors = brightness == Brightness.dark
        ? SgColors.dark(translucent: translucent)
        : SgColors.light(translucent: translucent);

    return MaterialApp(
      title: 'Story Generator',
      debugShowCheckedModeBanner: false,
      theme: buildSgTheme(colors),
      home: const _Shell(),
    );
  }
}

/// Janela: barra de título + tela inicial ou editor, com atalhos globais.
class _Shell extends ConsumerWidget {
  const _Shell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final hasProject = ref.watch(projectProvider.select((s) => s != null));

    return SgShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
            ProjectActions.newProject(context, ref),
        const SingleActivator(LogicalKeyboardKey.keyO, control: true): () =>
            ProjectActions.openFromBrowser(context, ref),
        const SingleActivator(
          LogicalKeyboardKey.keyS,
          control: true,
        ): () async {
          await ProjectActions.saveNow(context, ref);
          if (context.mounted && hasProject) {
            showSgToast(
              context,
              'Projeto salvo.',
              kind: SgToastKind.success,
              duration: const Duration(milliseconds: 1500),
            );
          }
        },
        const SingleActivator(
          LogicalKeyboardKey.keyS,
          control: true,
          shift: true,
        ): () =>
            ProjectActions.saveCopy(context, ref),
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
            showSettingsDialog(context),
        const SingleActivator(LogicalKeyboardKey.keyE, control: true): () {
          final hasImages =
              ref.read(projectProvider)?.project.images.isNotEmpty ?? false;
          if (hasImages && !ref.read(exportProvider.notifier).isRunning) {
            showExportDialog(context, ref);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Material(
          type: MaterialType.transparency,
          child: AnimatedContainer(
            duration: SgMetrics.medium,
            color: c.windowBackground,
            child: Column(
              children: [
                hasProject ? const _EditorTitleBar() : const _WelcomeTitleBar(),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: SgMetrics.medium,
                    switchInCurve: SgMetrics.curve,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween(begin: 0.985, end: 1.0).animate(animation),
                        child: child,
                      ),
                    ),
                    child: hasProject
                        ? const EditorScreen(key: ValueKey('editor'))
                        : const WelcomeScreen(key: ValueKey('welcome')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeTitleBar extends StatelessWidget {
  const _WelcomeTitleBar();

  @override
  Widget build(BuildContext context) {
    return SgTitleBar(
      trailing: SgIconButton(
        icon: CupertinoIcons.gear,
        tooltip: 'Configurações (Ctrl+,)',
        onPressed: () => showSettingsDialog(context),
      ),
    );
  }
}

class _EditorTitleBar extends ConsumerWidget {
  const _EditorTitleBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final name =
        ref.watch(projectProvider.select((s) => s?.project.name)) ?? '';
    final directory = ref.watch(projectProvider.select((s) => s?.directory));

    return SgTitleBar(
      leading: Row(
        children: [
          const AppGlyph(size: 22),
          const SizedBox(width: 14),
          SgIconButton(
            icon: CupertinoIcons.plus_square,
            tooltip: 'Novo projeto (Ctrl+N)',
            onPressed: () => ProjectActions.newProject(context, ref),
          ),
          SgIconButton(
            icon: CupertinoIcons.folder,
            tooltip: 'Abrir projeto (Ctrl+O)',
            onPressed: () => ProjectActions.openFromBrowser(context, ref),
          ),
        ],
      ),
      center: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SgText.headline(c),
            ),
          ),
          const SizedBox(height: 1),
          const _SaveStatusLabel(),
        ],
      ),
      trailing: Row(
        children: [
          MenuAnchor(
            alignmentOffset: const Offset(-170, 6),
            menuChildren: [
              MenuItemButton(
                leadingIcon: const Icon(CupertinoIcons.doc_on_doc, size: 15),
                trailingIcon: Text('Ctrl+Shift+S', style: SgText.caption(c)),
                onPressed: () => ProjectActions.saveCopy(context, ref),
                child: const Text('Salvar cópia…'),
              ),
              MenuItemButton(
                leadingIcon: const Icon(CupertinoIcons.folder, size: 15),
                onPressed: directory == null
                    ? null
                    : () => ProjectActions.revealInExplorer(directory),
                child: const Text('Mostrar no Explorer'),
              ),
              const Divider(height: 9, thickness: 0.5, indent: 8, endIndent: 8),
              MenuItemButton(
                leadingIcon: const Icon(CupertinoIcons.xmark_square, size: 15),
                onPressed: () =>
                    ref.read(projectProvider.notifier).closeProject(),
                child: const Text('Fechar projeto'),
              ),
            ],
            builder: (context, controller, _) => SgIconButton(
              icon: CupertinoIcons.ellipsis_circle,
              tooltip: 'Mais opções',
              active: controller.isOpen,
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
            ),
          ),
          SgIconButton(
            icon: CupertinoIcons.gear,
            tooltip: 'Configurações (Ctrl+,)',
            onPressed: () => showSettingsDialog(context),
          ),
          const SizedBox(width: 10),
          Consumer(
            builder: (context, ref, _) {
              final hasImages = ref.watch(
                projectProvider.select(
                  (s) => s?.project.images.isNotEmpty ?? false,
                ),
              );
              return SgButton(
                label: 'Exportar',
                icon: CupertinoIcons.square_arrow_up,
                variant: SgButtonVariant.primary,
                tooltip: hasImages
                    ? 'Exportar vídeo (Ctrl+E)'
                    : 'Adicione imagens para exportar',
                onPressed: hasImages
                    ? () => showExportDialog(context, ref)
                    : null,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SaveStatusLabel extends ConsumerWidget {
  const _SaveStatusLabel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final status = ref.watch(saveStatusProvider);
    final (text, color) = switch (status) {
      SaveStatus.saved => ('Salvo', c.textTertiary),
      SaveStatus.pending => ('Editado', c.textTertiary),
      SaveStatus.saving => ('Salvando…', c.textTertiary),
      SaveStatus.error => (
        'Erro ao salvar — tentando na próxima alteração',
        c.danger,
      ),
    };
    return AnimatedSwitcher(
      duration: SgMetrics.fast,
      child: Text(
        text,
        key: ValueKey(status),
        style: SgText.caption(c).copyWith(color: color, fontSize: 10.5),
      ),
    );
  }
}
