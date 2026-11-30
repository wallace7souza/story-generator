import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Atalhos de teclado que respeitam campos de texto.
///
/// Diferente de `CallbackShortcuts`, que consome a tecla sempre que ela
/// corresponde a um atalho, aqui teclas **sem Ctrl/Alt/Meta** (Backspace,
/// Delete, Espaço, setas, Home, Esc...) são devolvidas ao campo de texto em
/// foco — senão o usuário não consegue apagar ou mover o cursor.
/// Combinações com Ctrl/Alt (ex.: Ctrl+S) continuam funcionando ao digitar.
class SgShortcuts extends StatelessWidget {
  const SgShortcuts({
    super.key,
    required this.bindings,
    required this.child,
    this.autofocus = false,
  });

  final Map<SingleActivator, VoidCallback> bindings;
  final Widget child;
  final bool autofocus;

  /// Há um campo de texto com foco?
  static bool get isTyping {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    return context.widget is EditableText ||
        context.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    for (final entry in bindings.entries) {
      final activator = entry.key;
      if (!activator.accepts(event, keyboard)) continue;
      final hasModifier = activator.control || activator.alt || activator.meta;
      if (!hasModifier && isTyping) return KeyEventResult.ignored;
      entry.value();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Focus(
    autofocus: autofocus,
    canRequestFocus: autofocus,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: child,
  );
}
