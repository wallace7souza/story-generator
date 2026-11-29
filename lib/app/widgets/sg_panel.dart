import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/sg_theme.dart';

/// Superfície de vidro: desfoque do que está atrás + preenchimento
/// translúcido + borda fina. Use em elementos flutuantes (diálogos, HUDs).
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = SgMetrics.radiusLarge,
    this.padding,
    this.blur = 30,
    this.opacity,
    this.elevated = true,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final double blur;

  /// Opacidade do preenchimento (padrão depende do tema).
  final double? opacity;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final fill = c.panelRaised.withValues(
      alpha: opacity ?? (c.isDark ? 0.78 : 0.82),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: c.shadow,
                  blurRadius: 40,
                  offset: const Offset(0, 16),
                ),
                BoxShadow(
                  color: c.shadow.withValues(alpha: 0.15),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: c.borderStrong, width: 0.5),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Rótulo de seção com ação opcional à direita (ex.: botão "+").
class SgSectionHeader extends StatelessWidget {
  const SgSectionHeader({
    super.key,
    required this.label,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(14, 14, 10, 6),
  });

  final String label;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Padding(
      padding: padding,
      child: SizedBox(
        height: 22,
        child: Row(
          children: [
            Expanded(
              child: Text(label.toUpperCase(), style: SgText.sectionLabel(c)),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Separador fino.
class SgDivider extends StatelessWidget {
  const SgDivider({super.key, this.vertical = false, this.indent = 0});

  final bool vertical;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final color = context.sg.separator;
    return vertical
        ? Container(
            width: 0.5,
            margin: EdgeInsets.symmetric(vertical: indent),
            color: color,
          )
        : Container(
            height: 0.5,
            margin: EdgeInsets.symmetric(horizontal: indent),
            color: color,
          );
  }
}

/// Estado vazio discreto com ícone, título e dica.
class SgEmptyState extends StatelessWidget {
  const SgEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: compact ? 10 : 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 22 : 32, color: c.textTertiary),
          SizedBox(height: compact ? 6 : 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: SgText.secondary(c).copyWith(fontWeight: FontWeight.w500),
          ),
          if (message != null) ...[
            const SizedBox(height: 3),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: SgText.caption(c),
            ),
          ],
        ],
      ),
    );
  }
}

/// Linha de propriedade: rótulo à esquerda, controle à direita.
class SgPropertyRow extends StatelessWidget {
  const SgPropertyRow({
    super.key,
    required this.label,
    required this.child,
    this.labelWidth = 96,
  });

  final String label;
  final Widget child;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(label, style: SgText.secondary(c)),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
