import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_button.dart';
import '../../../app/widgets/sg_controls.dart';
import '../../../app/widgets/sg_dialog.dart';
import '../../../app/widgets/sg_interactive.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../../core/services/project_repository.dart';
import '../application/project_providers.dart';
import 'relative_date.dart';

/// Pede um nome (novo projeto, salvar cópia). Retorna `null` se cancelado.
Future<String?> askProjectName(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initial = '',
  IconData icon = CupertinoIcons.doc_text,
}) {
  return showSgDialog<String>(
    context,
    builder: (context) => _NameDialog(
      title: title,
      confirmLabel: confirmLabel,
      initial: initial,
      icon: icon,
    ),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.confirmLabel,
    required this.initial,
    required this.icon,
  });

  final String title;
  final String confirmLabel;
  final String initial;
  final IconData icon;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return SgDialog(
      title: widget.title,
      icon: widget.icon,
      actions: [
        SgButton(
          label: 'Cancelar',
          onPressed: () => Navigator.of(context).pop(),
        ),
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => SgButton(
            label: widget.confirmLabel,
            variant: SgButtonVariant.primary,
            onPressed: _controller.text.trim().isEmpty ? null : _submit,
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nome', style: SgText.secondary(c)),
          const SizedBox(height: 6),
          SgTextField(
            controller: _controller,
            autofocus: true,
            large: true,
            placeholder: 'Ex.: Promoção de verão',
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
    );
  }
}

/// Navegador da biblioteca de projetos. Retorna a pasta escolhida.
Future<String?> showProjectBrowser(BuildContext context) {
  return showSgDialog<String>(
    context,
    builder: (context) => const _ProjectBrowserDialog(),
  );
}

class _ProjectBrowserDialog extends ConsumerStatefulWidget {
  const _ProjectBrowserDialog();

  @override
  ConsumerState<_ProjectBrowserDialog> createState() =>
      _ProjectBrowserDialogState();
}

class _ProjectBrowserDialogState extends ConsumerState<_ProjectBrowserDialog> {
  late final Future<List<ProjectSummary>> _projects = ref
      .read(projectRepositoryProvider)
      .list();

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final currentId = ref.watch(projectProvider)?.project.id;
    return SgDialog(
      title: 'Abrir projeto',
      icon: CupertinoIcons.folder,
      width: 520,
      actions: [
        SgButton(
          label: 'Procurar pasta…',
          icon: CupertinoIcons.folder_open,
          variant: SgButtonVariant.plain,
          onPressed: () => Navigator.of(context).pop(_browseSentinel),
        ),
        SgButton(
          label: 'Cancelar',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      child: Container(
        height: 340,
        decoration: BoxDecoration(
          color: c.panel,
          borderRadius: BorderRadius.circular(SgMetrics.radius),
          border: Border.all(color: c.border, width: 0.5),
        ),
        child: FutureBuilder<List<ProjectSummary>>(
          future: _projects,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CupertinoActivityIndicator());
            }
            final projects = snapshot.data!;
            if (projects.isEmpty) {
              return const Center(
                child: SgEmptyState(
                  icon: CupertinoIcons.tray,
                  title: 'Nenhum projeto na biblioteca',
                  message: 'Crie um novo projeto para começar.',
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(6),
              itemCount: projects.length,
              itemBuilder: (context, i) => ProjectTile(
                name: projects[i].name,
                subtitle:
                    '${projects[i].imageCount} ${projects[i].imageCount == 1 ? 'imagem' : 'imagens'} · '
                    'editado ${relativeDate(projects[i].updatedAt)}',
                isCurrent: projects[i].id == currentId,
                onTap: () => Navigator.of(context).pop(projects[i].directory),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Valor especial retornado pelo navegador para "Procurar pasta…".
const String _browseSentinel = '\u0000browse';

bool isBrowseRequest(String? value) => value == _browseSentinel;

/// Linha de projeto usada no navegador e na tela inicial.
class ProjectTile extends StatelessWidget {
  const ProjectTile({
    super.key,
    required this.name,
    required this.subtitle,
    required this.onTap,
    this.isCurrent = false,
  });

  final String name;
  final String subtitle;
  final VoidCallback onTap;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return SgInteractive(
      onTap: onTap,
      builder: (context, hovered, pressed) => AnimatedContainer(
        duration: SgMetrics.fast,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: pressed
              ? c.controlPressed
              : hovered
              ? c.control
              : Colors.transparent,
          borderRadius: BorderRadius.circular(SgMetrics.radiusSmall + 1),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [c.trackImage, c.accent],
                ),
                borderRadius: BorderRadius.circular(5),
              ),
              child: const Icon(
                CupertinoIcons.film,
                size: 14,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SgText.headline(c),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SgText.caption(c),
                  ),
                ],
              ),
            ),
            if (isCurrent)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: c.selection,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Aberto',
                  style: SgText.caption(c).copyWith(color: c.accent),
                ),
              )
            else
              AnimatedOpacity(
                duration: SgMetrics.fast,
                opacity: hovered ? 1 : 0,
                child: Icon(
                  CupertinoIcons.chevron_right,
                  size: 13,
                  color: c.textTertiary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
