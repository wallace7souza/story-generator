import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/sg_theme.dart';
import 'sg_panel.dart';

enum SgToastKind { info, success, warning, error }

/// Notificação flutuante discreta no topo da janela (estilo HUD).
void showSgToast(
  BuildContext context,
  String message, {
  SgToastKind kind = SgToastKind.info,
  Duration duration = const Duration(seconds: 3),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(
      message: message,
      kind: kind,
      duration: duration,
      onDone: () => entry.remove(),
    ),
  );
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({
    required this.message,
    required this.kind,
    required this.duration,
    required this.onDone,
  });

  final String message;
  final SgToastKind kind;
  final Duration duration;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SgMetrics.medium,
  )..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    _timer?.cancel();
    if (!mounted) return;
    await _controller.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    final (icon, color) = switch (widget.kind) {
      SgToastKind.info => (CupertinoIcons.info_circle_fill, c.accent),
      SgToastKind.success => (CupertinoIcons.checkmark_circle_fill, c.success),
      SgToastKind.warning => (
        CupertinoIcons.exclamationmark_triangle_fill,
        c.warning,
      ),
      SgToastKind.error => (CupertinoIcons.xmark_octagon_fill, c.danger),
    };
    final curved = CurvedAnimation(parent: _controller, curve: SgMetrics.curve);
    return Positioned(
      top: SgMetrics.titleBarHeight + 12,
      left: 0,
      right: 0,
      child: Center(
        child: FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, -0.3),
              end: Offset.zero,
            ).animate(curved),
            child: Material(
              type: MaterialType.transparency,
              child: GestureDetector(
                onTap: _dismiss,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: GlassPanel(
                    radius: SgMetrics.radiusLarge,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 16, color: color),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(widget.message, style: SgText.body(c)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
