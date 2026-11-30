import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/app/widgets/sg_shortcuts.dart';

void main() {
  late int removed;
  late int saved;
  late TextEditingController controller;

  Future<void> pump(WidgetTester tester) async {
    removed = 0;
    saved = 0;
    controller = TextEditingController(text: 'Meu projeto');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SgShortcuts(
            autofocus: true,
            bindings: {
              const SingleActivator(LogicalKeyboardKey.backspace): () =>
                  removed++,
              const SingleActivator(LogicalKeyboardKey.delete): () => removed++,
              const SingleActivator(
                LogicalKeyboardKey.keyS,
                control: true,
              ): () =>
                  saved++,
            },
            child: Column(
              children: [
                TextField(key: const Key('nome'), controller: controller),
                const Text('fora'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('Backspace apaga o texto do campo em foco (bug relatado)', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('nome')));
    await tester.pump();
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();

    expect(controller.text, 'Meu proje');
    expect(removed, 0, reason: 'o atalho não pode disparar ao digitar');
  });

  testWidgets('Delete e setas também chegam ao campo', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('nome')));
    await tester.pump();
    controller.selection = const TextSelection.collapsed(offset: 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();

    expect(controller.text, 'e projeto');
    expect(removed, 0);
  });

  testWidgets('combinações com Ctrl funcionam mesmo digitando', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('nome')));
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

    expect(saved, 1);
  });

  testWidgets('fora de campos de texto, o atalho dispara', (tester) async {
    await pump(tester);
    // Foco no próprio SgShortcuts (autofocus), sem campo de texto.
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    expect(removed, 1);
    expect(controller.text, 'Meu projeto');
  });
}
