import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/sg_theme.dart';
import 'sg_interactive.dart';

/// Campo de texto compacto com anel de foco no acento.
class SgTextField extends StatefulWidget {
  const SgTextField({
    super.key,
    this.controller,
    this.initialValue,
    this.placeholder,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.large = false,
  });

  final TextEditingController? controller;
  final String? initialValue;
  final String? placeholder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final bool large;

  @override
  State<SgTextField> createState() => _SgTextFieldState();
}

class _SgTextFieldState extends State<SgTextField> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController(text: widget.initialValue);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(SgTextField old) {
    super.didUpdateWidget(old);
    // Atualiza com o valor externo só quando o usuário não está digitando.
    if (widget.controller == null &&
        !_focus.hasFocus &&
        widget.initialValue != null &&
        widget.initialValue != _controller.text) {
      _controller.text = widget.initialValue!;
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final focused = _focus.hasFocus;
    return AnimatedContainer(
      duration: SgMetrics.fast,
      height: widget.large ? 36 : SgMetrics.controlHeight,
      decoration: BoxDecoration(
        color: c.control,
        borderRadius: BorderRadius.circular(SgMetrics.radiusSmall),
        border: Border.all(
          color: focused ? c.accent : c.border,
          width: focused ? 1.5 : 0.5,
        ),
        boxShadow: focused
            ? [
                BoxShadow(
                  color: c.accent.withValues(alpha: 0.25),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        style: SgText.body(c).copyWith(fontSize: widget.large ? 14 : 13),
        cursorWidth: 1.5,
        cursorHeight: widget.large ? 17 : 15,
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: widget.placeholder,
          hintStyle: SgText.body(c).copyWith(color: c.textTertiary),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 9,
            vertical: 6,
          ),
        ),
      ),
    );
  }
}

/// Campo numérico com botões − / + (como o NSStepper).
class SgNumberStepper extends StatelessWidget {
  const SgNumberStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 9999,
    this.step = 1,
    this.suffix,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final int step;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    Widget stepButton(IconData icon, int delta) {
      final next = (value + delta).clamp(min, max);
      return SgInteractive(
        onTap: next == value ? null : () => onChanged(next),
        builder: (context, hovered, pressed) => Container(
          width: 26,
          height: SgMetrics.controlHeight,
          color: pressed
              ? c.controlPressed
              : hovered
              ? c.controlHover
              : Colors.transparent,
          child: Icon(
            icon,
            size: 12,
            color: next == value ? c.textTertiary : c.textSecondary,
          ),
        ),
      );
    }

    return Container(
      height: SgMetrics.controlHeight,
      decoration: BoxDecoration(
        color: c.control,
        borderRadius: BorderRadius.circular(SgMetrics.radiusSmall),
        border: Border.all(color: c.border, width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          stepButton(CupertinoIcons.minus, -step),
          Expanded(
            child: Text(
              suffix == null ? '$value' : '$value $suffix',
              textAlign: TextAlign.center,
              style: SgText.body(
                c,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          stepButton(CupertinoIcons.plus, step),
        ],
      ),
    );
  }
}

/// Controle segmentado (como o NSSegmentedControl), com indicador animado.
class SgSegmentedControl<T> extends StatelessWidget {
  const SgSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final keys = segments.keys.toList();
    final index = keys.indexOf(selected);
    return Container(
      height: SgMetrics.controlHeight,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.control,
        borderRadius: BorderRadius.circular(SgMetrics.radius - 1),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth / keys.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: SgMetrics.medium,
                curve: SgMetrics.curve,
                left: width * index,
                top: 0,
                bottom: 0,
                width: width,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.isDark ? const Color(0xFF636366) : Colors.white,
                    borderRadius: BorderRadius.circular(
                      SgMetrics.radiusSmall - 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: c.shadow.withValues(alpha: 0.3),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (final key in keys)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(key),
                        child: Center(
                          child: Text(
                            segments[key]!,
                            style: SgText.body(c).copyWith(
                              fontSize: 12,
                              fontWeight: key == selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Atalho de teclado exibido ao lado de itens de menu.
class SgShortcutLabel extends StatelessWidget {
  const SgShortcutLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: SgText.caption(context.sg));
}

/// Converte uma combinação em texto legível (ex.: "Ctrl+Shift+S").
String describeShortcut(SingleActivator a) {
  final parts = [
    if (a.control) 'Ctrl',
    if (a.shift) 'Shift',
    if (a.alt) 'Alt',
    a.trigger.keyLabel.toUpperCase(),
  ];
  return parts.join('+');
}
