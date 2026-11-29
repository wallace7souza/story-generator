import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_controls.dart';
import '../../../app/widgets/sg_dialog.dart';
import '../../../core/models/models.dart';
import '../../projects/application/project_actions.dart';
import '../../projects/application/project_providers.dart';

Future<void> showSettingsDialog(BuildContext context) =>
    showSgDialog<void>(context, builder: (_) => const _SettingsDialog());

class _SettingsDialog extends ConsumerWidget {
  const _SettingsDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final paths = ref.watch(appPathsProvider);

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: SgText.secondary(c)),
    );

    return SgDialog(
      title: 'Configurações',
      icon: CupertinoIcons.gear,
      width: 460,
      actions: [
        SgButton(
          label: 'Concluído',
          variant: SgButtonVariant.primary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          label('Aparência'),
          SgSegmentedControl<AppThemePreference>(
            segments: {for (final t in AppThemePreference.values) t: t.label},
            selected: settings.theme,
            onChanged: (t) => controller.update((s) => s.copyWith(theme: t)),
          ),
          const SizedBox(height: 18),
          label('Duração máxima por arquivo (novos projetos)'),
          SizedBox(
            width: 160,
            child: SgNumberStepper(
              value: settings.defaultMaxSegmentMs ~/ 1000,
              min: ExportSettings.minSegmentMs ~/ 1000,
              max: ExportSettings.maxSegmentMs ~/ 1000,
              step: 5,
              suffix: 's',
              onChanged: (v) => controller.update(
                (s) => s.copyWith(defaultMaxSegmentMs: v * 1000),
              ),
            ),
          ),
          const SizedBox(height: 18),
          label('Biblioteca de projetos'),
          Row(
            children: [
              Expanded(
                child: Text(
                  paths.root,
                  style: SgText.caption(c).copyWith(height: 1.4),
                ),
              ),
              const SizedBox(width: 10),
              SgButton(
                label: 'Abrir',
                icon: CupertinoIcons.folder,
                onPressed: () => ProjectActions.revealInExplorer(paths.root),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Story Generator 0.1.0 · funciona totalmente offline',
            style: SgText.caption(c),
          ),
        ],
      ),
    );
  }
}
