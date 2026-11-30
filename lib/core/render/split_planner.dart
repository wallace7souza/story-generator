import 'dart:math' as math;

import '../timeline/timeline.dart';

/// Uma parte do vídeo final, em frames da timeline global (`[início, fim)`).
class SegmentRange {
  const SegmentRange(this.startFrame, this.endFrame);

  final int startFrame;
  final int endFrame;

  int get frames => endFrame - startFrame;

  @override
  bool operator ==(Object other) =>
      other is SegmentRange &&
      other.startFrame == startFrame &&
      other.endFrame == endFrame;

  @override
  int get hashCode => Object.hash(startFrame, endFrame);

  @override
  String toString() => 'SegmentRange($startFrame–$endFrame)';
}

/// Como cada corte foi escolhido (para exibir ao usuário).
enum CutKind {
  /// Entre duas imagens (troca seca ou logo antes/depois de uma transição).
  betweenImages,

  /// No meio de uma imagem, por não haver troca dentro do limite.
  midImage,

  /// Dentro de uma transição: só quando a transição sozinha é maior que o
  /// limite por arquivo (inevitável).
  insideTransition,
}

class SplitPlan {
  const SplitPlan({
    required this.segments,
    required this.cutFrames,
    required this.cutKinds,
  });

  final List<SegmentRange> segments;

  /// Frames onde cada nova parte começa (sem o 0).
  final List<int> cutFrames;
  final List<CutKind> cutKinds;

  int get count => segments.length;
}

/// Decide onde dividir o vídeo em arquivos de até [maxFrames] frames.
///
/// Regras (especificação, seção 12):
/// 1. quantas partes forem necessárias;
/// 2. preferir cortes entre imagens;
/// 3. permitir corte no meio de uma imagem quando necessário;
/// 6. nunca cortar dentro de uma transição (salvo se ela for maior que o
///    limite);
/// 7. nenhuma parte passa do limite.
///
/// Para evitar partes minúsculas, um corte entre imagens só é usado se a
/// parte resultante tiver pelo menos [minPreferredFraction] do limite;
/// abaixo disso, é melhor encher a parte e cortar no meio da imagem.
abstract final class SplitPlanner {
  static const double minPreferredFraction = 0.5;

  static SplitPlan plan(Timeline timeline, {required int maxFrames}) {
    assert(maxFrames > 0);
    final total = timeline.totalFrames;
    if (total <= maxFrames) {
      return SplitPlan(
        segments: total == 0 ? const [] : [SegmentRange(0, total)],
        cutFrames: const [],
        cutKinds: const [],
      );
    }

    // Pontos entre imagens, fora de transições.
    final candidates = <int>{};
    for (final clip in timeline.clips.skip(1)) {
      candidates.add(clip.startFrame); // antes da transição (ou troca seca)
      if (clip.hasTransition) candidates.add(clip.transitionEndFrame);
    }
    final sorted = candidates.where((f) => f > 0 && f < total).toList()..sort();

    // Intervalos proibidos: o interior de cada transição.
    final transitions = [
      for (final clip in timeline.clips)
        if (clip.hasTransition) (clip.startFrame, clip.transitionEndFrame),
    ];
    (int, int)? transitionAt(int f) {
      for (final t in transitions) {
        if (f > t.$1 && f < t.$2) return t;
      }
      return null;
    }

    final cuts = <int>[];
    final kinds = <CutKind>[];
    var start = 0;
    while (total - start > maxFrames) {
      final limit = start + maxFrames;
      final minPreferred = start + (maxFrames * minPreferredFraction).ceil();

      // 1) Melhor corte entre imagens: o mais tardio dentro do limite.
      final between = sorted.lastWhere(
        (f) => f > start && f <= limit && f >= minPreferred,
        orElse: () => -1,
      );
      if (between > 0) {
        cuts.add(between);
        kinds.add(CutKind.betweenImages);
        start = between;
        continue;
      }

      // 2) No meio de uma imagem, no limite — recuando para antes de uma
      //    transição que esteja em andamento.
      var cut = limit;
      var kind = CutKind.midImage;
      final inside = transitionAt(cut);
      if (inside != null) {
        if (inside.$1 > start) {
          cut = inside.$1;
        } else {
          kind = CutKind.insideTransition; // transição maior que o limite
        }
      }
      cut = math.max(cut, start + 1);
      cuts.add(cut);
      kinds.add(kind);
      start = cut;
    }

    final bounds = [0, ...cuts, total];
    return SplitPlan(
      segments: [
        for (var i = 0; i < bounds.length - 1; i++)
          SegmentRange(bounds[i], bounds[i + 1]),
      ],
      cutFrames: List.unmodifiable(cuts),
      cutKinds: List.unmodifiable(kinds),
    );
  }
}
