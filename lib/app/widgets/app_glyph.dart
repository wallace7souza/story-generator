import 'package:flutter/material.dart';

/// Ícone do aplicativo: um "story" vertical com gradiente e um botão play.
///
/// Desenhado só com formas (sem fonte de ícones), para ser idêntico no app
/// e nos arquivos de ícone gerados por `tool/render_icon_test.dart`.
class AppGlyph extends StatelessWidget {
  const AppGlyph({super.key, this.size = 64, this.shadow = true});

  final double size;

  /// Sombra colorida (desligada ao gerar o arquivo de ícone).
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.24;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF7A59), Color(0xFFE5398F), Color(0xFF6E4BF2)],
        ),
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: const Color(0xFFE5398F).withValues(alpha: 0.35),
                  blurRadius: size * 0.3,
                  offset: Offset(0, size * 0.1),
                ),
              ]
            : null,
      ),
      child: Center(
        child: Container(
          width: size * 0.36,
          height: size * 0.6,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(size * 0.07),
            border: Border.all(color: Colors.white, width: size * 0.035),
          ),
          child: Center(
            child: CustomPaint(
              size: Size.square(size * 0.2),
              painter: _PlayPainter(),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Triângulo levemente deslocado para a direita (centro óptico).
    final path = Path()
      ..moveTo(w * 0.22, h * 0.08)
      ..lineTo(w * 0.95, h * 0.5)
      ..lineTo(w * 0.22, h * 0.92)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PlayPainter oldDelegate) => false;
}
