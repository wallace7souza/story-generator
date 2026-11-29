import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_controls.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/time_format.dart';
import '../../audio/presentation/audio_inspector.dart';
import '../../images/presentation/image_inspector.dart';
import '../../overlays/presentation/overlay_inspector.dart';
import '../../projects/application/project_actions.dart';
import '../../projects/application/project_providers.dart';
import '../application/selection.dart';

/// Painel direito: propriedades do elemento selecionado (ou do projeto,
/// quando nada está selecionado).
class InspectorPanel extends ConsumerWidget {
  const InspectorPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final imageId = ref.watch(selectedImageIdProvider);
    final overlayId = ref.watch(selectedOverlayIdProvider);
    final audioSelected = ref.watch(audioSelectedProvider);
    return AnimatedSwitcher(
      duration: SgMetrics.fast,
      child: audioSelected
          ? const AudioInspector(key: ValueKey('audio'))
          : imageId != null
          ? ImageInspector(key: ValueKey(imageId), imageId: imageId)
          : overlayId != null
          ? OverlayInspector(key: ValueKey(overlayId), overlayId: overlayId)
          : const ProjectInspector(key: ValueKey('project')),
    );
  }
}

/// Propriedades do projeto.
class ProjectInspector extends ConsumerWidget {
  const ProjectInspector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final session = ref.watch(projectProvider);
    final timeline = ref.watch(timelineProvider);
    if (session == null) return const SizedBox.shrink();
    final project = session.project;
    final controller = ref.read(projectProvider.notifier);
    final totalMs = timeline?.totalMs ?? 0;
    final maxSegmentMs = project.export.maxSegmentDurationMs;
    final files = totalMs == 0 ? 0 : (totalMs / maxSegmentMs).ceil();

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        const SgSectionHeader(label: 'Projeto'),
        SgPropertyRow(
          label: 'Nome',
          child: SgTextField(
            // A chave reinicia o campo ao trocar de projeto.
            key: ValueKey(project.id),
            initialValue: project.name,
            onChanged: controller.rename,
          ),
        ),
        SgPropertyRow(
          label: 'Imagens',
          child: Text('${project.images.length}', style: SgText.body(c)),
        ),
        SgPropertyRow(
          label: 'Overlays',
          child: Text('${project.overlays.length}', style: SgText.body(c)),
        ),
        const SizedBox(height: 6),
        const SgDivider(indent: 14),
        const SgSectionHeader(label: 'Vídeo'),
        SgPropertyRow(
          label: 'Resolução',
          child: Text(
            '${project.canvas.width} × ${project.canvas.height} (9:16)',
            style: SgText.body(c),
          ),
        ),
        SgPropertyRow(
          label: 'Quadros',
          child: Text('${project.canvas.fps} fps', style: SgText.body(c)),
        ),
        SgPropertyRow(
          label: 'Duração',
          child: Text(formatTimecode(totalMs), style: SgText.body(c)),
        ),
        SgPropertyRow(
          label: 'Limite/arquivo',
          child: SgNumberStepper(
            value: maxSegmentMs ~/ 1000,
            min: ExportSettings.minSegmentMs ~/ 1000,
            max: ExportSettings.maxSegmentMs ~/ 1000,
            step: 5,
            suffix: 's',
            onChanged: (seconds) => controller.update(
              (p) => p.copyWith(
                export: p.export.copyWith(maxSegmentDurationMs: seconds * 1000),
              ),
            ),
          ),
        ),
        SgPropertyRow(
          label: 'Arquivos',
          child: Text(
            files == 0
                ? '—'
                : '≈ $files ${files == 1 ? 'arquivo' : 'arquivos'}',
            style: SgText.body(c),
          ),
        ),
        const SizedBox(height: 6),
        const SgDivider(indent: 14),
        const SgSectionHeader(label: 'Pasta do projeto'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            session.directory,
            style: SgText.caption(c).copyWith(height: 1.4),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SgButton(
              label: 'Mostrar no Explorer',
              icon: CupertinoIcons.folder,
              onPressed: () =>
                  ProjectActions.revealInExplorer(session.directory),
            ),
          ),
        ),
        const SizedBox(height: 18),
        const SgEmptyState(
          icon: CupertinoIcons.cursor_rays,
          title: 'Nenhum elemento selecionado',
          message:
              'Selecione uma imagem ou overlay\npara editar suas propriedades.',
          compact: true,
        ),
      ],
    );
  }
}
