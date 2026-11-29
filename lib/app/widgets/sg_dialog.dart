import 'package:flutter/material.dart';

import '../theme/sg_theme.dart';
import 'sg_panel.dart';

/// Abre um diálogo modal com entrada suave (fade + leve escala), como as
/// folhas do macOS.
Future<T?> showSgDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: 'Fechar',
    barrierColor: Colors.black.withValues(alpha: 0.28),
    transitionDuration: SgMetrics.medium,
    pageBuilder: (context, _, _) => builder(context),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: SgMetrics.curve);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Moldura padrão de diálogo: título, conteúdo e ações à direita.
class SgDialog extends StatelessWidget {
  const SgDialog({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.width = 420,
    this.icon,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;
  final double width;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Center(
      child: SizedBox(
        width: width,
        child: Material(
          type: MaterialType.transparency,
          child: GlassPanel(
            radius: SgMetrics.radiusXL,
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: c.accent),
                      const SizedBox(width: 8),
                    ],
                    Expanded(child: Text(title, style: SgText.title(c))),
                  ],
                ),
                const SizedBox(height: 16),
                child,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (var i = 0; i < actions.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        actions[i],
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
