import 'package:flutter/material.dart';

import '../theme/sg_theme.dart';
import 'sg_interactive.dart';

enum SgButtonVariant {
  /// Ação principal (acento azul). Use no máximo uma por área.
  primary,

  /// Botão neutro com fundo sutil.
  secondary,

  /// Apenas texto/ícone; fundo aparece no hover.
  plain,

  /// Ação destrutiva.
  destructive,
}

/// Botão discreto no estilo macOS.
class SgButton extends StatelessWidget {
  const SgButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.variant = SgButtonVariant.secondary,
    this.large = false,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final SgButtonVariant variant;
  final bool large;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final enabled = onPressed != null;
    Widget button = SgInteractive(
      onTap: onPressed,
      builder: (context, hovered, pressed) {
        final (bg, fg) = switch (variant) {
          SgButtonVariant.primary => (
            pressed
                ? c.accent.withValues(alpha: 0.85)
                : hovered
                ? c.accentHover
                : c.accent,
            c.onAccent,
          ),
          SgButtonVariant.secondary => (
            pressed
                ? c.controlPressed
                : hovered
                ? c.controlHover
                : c.control,
            c.textPrimary,
          ),
          SgButtonVariant.plain => (
            pressed
                ? c.controlPressed
                : hovered
                ? c.control
                : Colors.transparent,
            c.textPrimary,
          ),
          SgButtonVariant.destructive => (
            pressed
                ? c.danger.withValues(alpha: 0.85)
                : hovered
                ? c.danger.withValues(alpha: 0.92)
                : c.danger,
            Colors.white,
          ),
        };
        return AnimatedOpacity(
          duration: SgMetrics.fast,
          opacity: enabled ? 1 : 0.4,
          child: AnimatedContainer(
            duration: SgMetrics.fast,
            curve: SgMetrics.curve,
            height: large ? 34 : SgMetrics.controlHeight,
            padding: EdgeInsets.symmetric(horizontal: large ? 16 : 11),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(
                large ? SgMetrics.radius : SgMetrics.radiusSmall,
              ),
              border: variant == SgButtonVariant.secondary
                  ? Border.all(color: c.border, width: 0.5)
                  : null,
              boxShadow: variant == SgButtonVariant.primary && enabled
                  ? [
                      BoxShadow(
                        color: c.accent.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: large ? 16 : 14, color: fg),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: SgText.body(c).copyWith(
                    color: fg,
                    fontWeight: FontWeight.w500,
                    fontSize: large ? 13.5 : 13,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (tooltip != null) button = Tooltip(message: tooltip, child: button);
    return button;
  }
}

/// Botão de ícone para barras de ferramentas.
class SgIconButton extends StatelessWidget {
  const SgIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.size = 28,
    this.iconSize = 16,
    this.active = false,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;

  /// Destaca o botão (ex.: modo ligado).
  final bool active;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: SgInteractive(
        onTap: onPressed,
        builder: (context, hovered, pressed) => AnimatedContainer(
          duration: SgMetrics.fast,
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active
                ? c.selection
                : pressed
                ? c.controlPressed
                : hovered
                ? c.controlHover
                : Colors.transparent,
            borderRadius: BorderRadius.circular(SgMetrics.radiusSmall),
          ),
          child: Icon(
            icon,
            size: iconSize,
            color: !enabled
                ? c.textTertiary.withValues(alpha: 0.5)
                : active
                ? c.accent
                : color ?? c.textSecondary,
          ),
        ),
      ),
    );
  }
}
