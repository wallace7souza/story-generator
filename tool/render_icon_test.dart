// Gera assets/branding/app_icon.png a partir do widget AppGlyph.
//
//   flutter test tool/render_icon_test.dart
//
// (Fica em tool/ para não rodar junto com a suíte normal de testes.)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/app/widgets/app_glyph.dart';

void main() {
  testWidgets('renderiza o ícone do aplicativo', (tester) async {
    const size = 1024.0;
    // Margem para o ícone respirar no menu Iniciar e na barra de tarefas.
    const glyph = size * 0.86;
    final key = GlobalKey();
    tester.view.physicalSize = const Size(size, size);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: const SizedBox(
            width: size,
            height: size,
            child: Center(child: AppGlyph(size: glyph, shadow: false)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final out = File('assets/branding/app_icon.png');
      await out.parent.create(recursive: true);
      await out.writeAsBytes(png!.buffer.asUint8List());
    });
    expect(File('assets/branding/app_icon.png').existsSync(), isTrue);
  });
}
