import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/sg_theme.dart';
import '../widgets/sg_interactive.dart';

/// Barra de título unificada com a barra de ferramentas (como no macOS):
/// arrastável, com conteúdo à esquerda, centro e direita, e controles de
/// janela discretos no canto.
class SgTitleBar extends StatelessWidget {
  const SgTitleBar({super.key, this.leading, this.center, this.trailing});

  final Widget? leading;
  final Widget? center;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Container(
      height: SgMetrics.titleBarHeight,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.separator, width: 0.5)),
      ),
      child: Stack(
        children: [
          // Área de arrasto em toda a barra; botões por cima a interceptam.
          const Positioned.fill(child: _DragArea()),
          Row(
            children: [
              const SizedBox(width: 14),
              ?leading,
              const Spacer(),
              ?trailing,
              const SizedBox(width: 10),
              const _WindowControls(),
              const SizedBox(width: 6),
            ],
          ),
          // Fora do próprio conteúdo, o Center não captura cliques: eles
          // seguem para a área de arrasto e os botões abaixo.
          if (center != null) Positioned.fill(child: Center(child: center)),
        ],
      ),
    );
  }
}

class _DragArea extends StatelessWidget {
  const _DragArea();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => windowManager.startDragging(),
      onDoubleTap: () async {
        if (await windowManager.isMaximized()) {
          await windowManager.unmaximize();
        } else {
          await windowManager.maximize();
        }
      },
    );
  }
}

class _WindowControls extends StatefulWidget {
  const _WindowControls();

  @override
  State<_WindowControls> createState() => _WindowControlsState();
}

class _WindowControlsState extends State<_WindowControls> with WindowListener {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.isMaximized().then((v) {
      if (mounted) setState(() => _maximized = v);
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ControlButton(
          icon: CupertinoIcons.minus,
          tooltip: 'Minimizar',
          onTap: windowManager.minimize,
        ),
        _ControlButton(
          icon: _maximized
              ? CupertinoIcons.arrow_down_right_arrow_up_left
              : CupertinoIcons.arrow_up_left_arrow_down_right,
          tooltip: _maximized ? 'Restaurar' : 'Maximizar',
          onTap: _maximized ? windowManager.unmaximize : windowManager.maximize,
        ),
        _ControlButton(
          icon: CupertinoIcons.xmark,
          tooltip: 'Fechar',
          onTap: windowManager.close,
          destructive: true,
        ),
      ],
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Tooltip(
      message: tooltip,
      child: SgInteractive(
        onTap: onTap,
        builder: (context, hovered, pressed) {
          final hoverColor = destructive ? c.danger : c.controlHover;
          return AnimatedContainer(
            duration: SgMetrics.fast,
            width: 34,
            height: 30,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              color: hovered || pressed ? hoverColor : Colors.transparent,
              borderRadius: BorderRadius.circular(SgMetrics.radiusSmall),
            ),
            child: Icon(
              icon,
              size: 13,
              color: destructive && (hovered || pressed)
                  ? Colors.white
                  : c.textSecondary,
            ),
          );
        },
      ),
    );
  }
}
