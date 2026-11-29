import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/app_glyph.dart';
import '../../../app/widgets/sg_panel.dart';
import '../application/project_actions.dart';
import '../application/project_providers.dart';
import 'project_dialogs.dart';
import 'relative_date.dart';

/// Tela exibida quando nenhum projeto está aberto.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sg;
    final recents = ref.watch(settingsProvider.select((s) => s.recentProjects));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880, maxHeight: 520),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Apresentação + ações principais
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 48, 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppGlyph(size: 76),
                    const SizedBox(height: 26),
                    Text('Story Generator', style: SgText.largeTitle(c)),
                    const SizedBox(height: 8),
                    Text(
                      'Transforme sequências de imagens em vídeos verticais\n'
                      'prontos para os Stories do Instagram.',
                      style: SgText.body(
                        c,
                      ).copyWith(color: c.textSecondary, height: 1.45),
                    ),
                    const SizedBox(height: 32),
                    _WelcomeAction(
                      icon: CupertinoIcons.plus_square_fill,
                      title: 'Novo projeto',
                      subtitle: 'Comece uma nova sequência  ·  Ctrl+N',
                      onTap: () => ProjectActions.newProject(context, ref),
                    ),
                    const SizedBox(height: 8),
                    _WelcomeAction(
                      icon: CupertinoIcons.folder_fill,
                      title: 'Abrir projeto…',
                      subtitle:
                          'Escolha da biblioteca ou de uma pasta  ·  Ctrl+O',
                      onTap: () => ProjectActions.openFromBrowser(context, ref),
                    ),
                  ],
                ),
              ),
            ),
            // Recentes
            SizedBox(
              width: 360,
              child: Container(
                decoration: BoxDecoration(
                  color: c.panel,
                  borderRadius: BorderRadius.circular(SgMetrics.radiusXL),
                  border: Border.all(color: c.border, width: 0.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SgSectionHeader(
                      label: 'Recentes',
                      padding: EdgeInsets.fromLTRB(16, 14, 12, 4),
                    ),
                    Expanded(
                      child: recents.isEmpty
                          ? const Center(
                              child: SgEmptyState(
                                icon: CupertinoIcons.clock,
                                title: 'Nenhum projeto recente',
                                message: 'Os projetos abertos aparecem aqui.',
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                              itemCount: recents.length,
                              itemBuilder: (context, i) {
                                final r = recents[i];
                                return ProjectTile(
                                  name: r.name,
                                  subtitle:
                                      'Aberto ${relativeDate(r.openedAt)}',
                                  onTap: () => ProjectActions.openDirectory(
                                    context,
                                    ref,
                                    r.directory,
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeAction extends StatelessWidget {
  const _WelcomeAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return SizedBox(
      width: 340,
      child: _HoverCard(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, size: 22, color: c.accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: SgText.headline(c)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: SgText.caption(c)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HoverCard extends StatefulWidget {
  const _HoverCard({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<_HoverCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: SgMetrics.fast,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: _hover ? c.controlHover : c.control,
            borderRadius: BorderRadius.circular(SgMetrics.radiusLarge),
            border: Border.all(color: c.border, width: 0.5),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Mostra o caminho de forma curta (últimas duas partes).
String shortPath(String path) {
  final parts = path.split(Platform.pathSeparator);
  return parts.length <= 2
      ? path
      : '…${Platform.pathSeparator}${parts.sublist(parts.length - 2).join(Platform.pathSeparator)}';
}
