/// Tipo de transição de entrada de uma imagem.
///
/// A transição pertence à imagem que *entra* na sequência. A primeira imagem
/// nunca tem transição de entrada.
enum TransitionType {
  none('none', 'Nenhuma'),
  fade('fade', 'Fade'),
  dissolve('dissolve', 'Dissolver'),
  slideLeft('slide-left', 'Deslizar para a esquerda'),
  slideRight('slide-right', 'Deslizar para a direita'),
  slideUp('slide-up', 'Deslizar para cima'),
  slideDown('slide-down', 'Deslizar para baixo');

  const TransitionType(this.id, this.label);

  /// Identificador estável usado no JSON.
  final String id;

  /// Rótulo exibido na interface.
  final String label;

  static TransitionType fromId(String? id) =>
      values.firstWhere((t) => t.id == id, orElse: () => TransitionType.none);
}

/// Como a imagem é ajustada ao canvas, sempre sem distorcer a proporção.
enum FitMode {
  /// Preenche todo o canvas, cortando o excedente.
  cover('cover', 'Preencher'),

  /// Cabe inteira no canvas, com bordas vazias se necessário.
  contain('contain', 'Ajustar'),

  /// Escala base 1:1 com os pixels originais; zoom e posição livres.
  custom('custom', 'Personalizado');

  const FitMode(this.id, this.label);

  final String id;
  final String label;

  static FitMode fromId(String? id) =>
      values.firstWhere((m) => m.id == id, orElse: () => FitMode.cover);
}
