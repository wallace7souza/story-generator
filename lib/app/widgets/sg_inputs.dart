import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/sg_theme.dart';
import 'sg_interactive.dart';

/// Slider fino com botão branco, como o NSSlider.
class SgSlider extends StatelessWidget {
  const SgSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.onChangeEnd,
  });

  final double value;
  final double min;
  final double max;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: c.accent,
        inactiveTrackColor: c.controlPressed,
        disabledActiveTrackColor: c.textTertiary,
        disabledInactiveTrackColor: c.control,
        thumbColor: Colors.white,
        disabledThumbColor: c.textTertiary,
        overlayShape: SliderComponentShape.noOverlay,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 8,
          elevation: 2,
          pressedElevation: 3,
        ),
        trackShape: const RoundedRectSliderTrackShape(),
        padding: EdgeInsets.zero,
      ),
      child: SizedBox(
        height: SgMetrics.controlHeight,
        child: Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
          onChangeEnd: onChangeEnd,
        ),
      ),
    );
  }
}

/// Campo numérico com casas decimais, sufixo e ajuste por ↑/↓.
///
/// O valor é confirmado ao pressionar Enter, ao sair do campo ou ao usar as
/// setas (Shift = passo × 10).
class SgNumberField extends StatefulWidget {
  const SgNumberField({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = double.negativeInfinity,
    this.max = double.infinity,
    this.step = 1,
    this.decimals = 0,
    this.suffix,
    this.enabled = true,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final double min;
  final double max;
  final double step;
  final int decimals;
  final String? suffix;
  final bool enabled;

  @override
  State<SgNumberField> createState() => _SgNumberFieldState();
}

class _SgNumberFieldState extends State<SgNumberField> {
  late final TextEditingController _controller = TextEditingController(
    text: _format(widget.value),
  );
  late final FocusNode _focus = FocusNode(onKeyEvent: _onKey);

  String _format(double v) =>
      v.toStringAsFixed(widget.decimals).replaceAll('.', ',');

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(SgNumberField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _format(widget.value) != _controller.text) {
      _controller.text = _format(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  void _emit(double v) {
    final clamped = v.clamp(widget.min, widget.max).toDouble();
    _controller.text = _format(clamped);
    if (clamped != widget.value) widget.onChanged(clamped);
  }

  void _commit() {
    final parsed = _parse(_controller.text);
    if (parsed == null) {
      _controller.text = _format(widget.value);
      return;
    }
    _emit(parsed);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final step = widget.step * (shift ? 10 : 1);
    final current = _parse(_controller.text) ?? widget.value;
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _emit(current + step);
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _emit(current - step);
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final focused = _focus.hasFocus;
    return AnimatedOpacity(
      duration: SgMetrics.fast,
      opacity: widget.enabled ? 1 : 0.45,
      child: AnimatedContainer(
        duration: SgMetrics.fast,
        height: SgMetrics.controlHeight,
        decoration: BoxDecoration(
          color: c.control,
          borderRadius: BorderRadius.circular(SgMetrics.radiusSmall),
          border: Border.all(
            color: focused ? c.accent : c.border,
            width: focused ? 1.5 : 0.5,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                enabled: widget.enabled,
                textAlign: TextAlign.right,
                onSubmitted: (_) => _commit(),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
                ],
                style: SgText.body(
                  c,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                cursorWidth: 1.5,
                cursorHeight: 15,
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                ),
              ),
            ),
            if (widget.suffix != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(widget.suffix!, style: SgText.caption(c)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Botão de menu suspenso (como o NSPopUpButton).
class SgPopupButton<T> extends StatelessWidget {
  const SgPopupButton({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.enabled = true,
  });

  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        for (final entry in items.entries)
          MenuItemButton(
            leadingIcon: SizedBox(
              width: 14,
              child: entry.key == value
                  ? const Icon(CupertinoIcons.checkmark_alt, size: 14)
                  : null,
            ),
            onPressed: () => onChanged(entry.key),
            child: Text(entry.value),
          ),
      ],
      builder: (context, controller, _) => SgInteractive(
        onTap: enabled
            ? () => controller.isOpen ? controller.close() : controller.open()
            : null,
        builder: (context, hovered, pressed) => AnimatedOpacity(
          duration: SgMetrics.fast,
          opacity: enabled ? 1 : 0.45,
          child: AnimatedContainer(
            duration: SgMetrics.fast,
            height: SgMetrics.controlHeight,
            padding: const EdgeInsets.only(left: 9, right: 5),
            decoration: BoxDecoration(
              color: pressed || controller.isOpen
                  ? c.controlPressed
                  : hovered
                  ? c.controlHover
                  : c.control,
              borderRadius: BorderRadius.circular(SgMetrics.radiusSmall),
              border: Border.all(color: c.border, width: 0.5),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    items[value] ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SgText.body(c),
                  ),
                ),
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(
                    CupertinoIcons.chevron_up_chevron_down,
                    size: 11,
                    color: Colors.white,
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
