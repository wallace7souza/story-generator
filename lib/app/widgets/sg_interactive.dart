import 'package:flutter/material.dart';

typedef SgInteractiveBuilder =
    Widget Function(BuildContext context, bool hovered, bool pressed);

/// Base para controles com estados de hover/pressão sem ondulação Material.
class SgInteractive extends StatefulWidget {
  const SgInteractive({
    super.key,
    required this.builder,
    this.onTap,
    this.onDoubleTap,
    this.enabled = true,
    this.cursor = SystemMouseCursors.basic,
  });

  final SgInteractiveBuilder builder;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final bool enabled;
  final MouseCursor cursor;

  @override
  State<SgInteractive> createState() => _SgInteractiveState();
}

class _SgInteractiveState extends State<SgInteractive> {
  bool _hovered = false;
  bool _pressed = false;

  bool get _active => widget.enabled && widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: _active ? widget.cursor : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _active ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _active ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: _active ? () => setState(() => _pressed = false) : null,
        onTap: _active ? widget.onTap : null,
        onDoubleTap: widget.enabled ? widget.onDoubleTap : null,
        child: widget.builder(context, _hovered && _active, _pressed),
      ),
    );
  }
}
