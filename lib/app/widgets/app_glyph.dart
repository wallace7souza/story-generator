import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Ícone do aplicativo: um "story" vertical com gradiente.
class AppGlyph extends StatelessWidget {
  const AppGlyph({super.key, this.size = 64});

  final double size;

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
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE5398F).withValues(alpha: 0.35),
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.1),
          ),
        ],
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
          child: Icon(
            CupertinoIcons.play_fill,
            color: Colors.white,
            size: size * 0.22,
          ),
        ),
      ),
    );
  }
}
