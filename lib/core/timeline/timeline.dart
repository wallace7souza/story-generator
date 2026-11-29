import 'dart:math' as math;

import '../models/enums.dart';
import '../models/image_item.dart';

/// Converte milissegundos para frames inteiros (arredondando ao mais próximo).
///
/// Toda a matemática da timeline é feita em frames para que preview,
/// render e divisão de arquivos concordem exatamente: 1000/30 ms não é inteiro.
int msToFrames(int ms, int fps) => (ms * fps / 1000).round();

/// Converte frames para milissegundos (arredondando ao mais próximo).
int framesToMs(int frames, int fps) => (frames * 1000 / fps).round();

/// Posição de uma imagem na timeline global.
class TimelineClip {
  const TimelineClip({
    required this.index,
    required this.imageId,
    required this.startFrame,
    required this.durationFrames,
    required this.transition,
    required this.transitionFrames,
    required this.requestedTransitionFrames,
  });

  /// Posição da imagem na sequência.
  final int index;
  final String imageId;

  /// Frame em que a imagem começa a aparecer (início da transição de entrada).
  final int startFrame;

  /// Duração total de exibição, incluindo a transição de entrada.
  final int durationFrames;

  /// Transição efetiva (sempre [TransitionType.none] na primeira imagem
  /// ou quando a duração efetiva é zero).
  final TransitionType transition;

  /// Duração efetiva da transição de entrada, após validação.
  final int transitionFrames;

  /// Duração pedida pelo usuário, antes de ser limitada.
  final int requestedTransitionFrames;

  /// Primeiro frame após o fim da imagem (exclusivo).
  int get endFrame => startFrame + durationFrames;

  /// Primeiro frame em que a imagem está totalmente visível.
  int get transitionEndFrame => startFrame + transitionFrames;

  bool get hasTransition => transitionFrames > 0;

  /// `true` se a transição pedida precisou ser encurtada.
  bool get transitionWasClamped =>
      requestedTransitionFrames != transitionFrames;
}

/// O que deve ser exibido em um frame específico.
class TimelineFrameState {
  const TimelineFrameState({
    required this.clipIndex,
    this.previousClipIndex,
    this.transitionProgress = 1,
  });

  /// Imagem que está entrando (ou visível sozinha).
  final int clipIndex;

  /// Imagem que está saindo, durante uma transição.
  final int? previousClipIndex;

  /// 0 = início da transição, 1 = imagem totalmente visível.
  final double transitionProgress;

  bool get inTransition => previousClipIndex != null;
}

/// Timeline global calculada a partir da sequência de imagens.
///
/// Regras:
/// * `T = Σ durações − Σ transições`.
/// * A transição de uma imagem sobrepõe o final da imagem anterior.
/// * A primeira imagem não tem transição de entrada.
/// * Uma transição nunca é maior que a própria imagem nem que a parte da
///   imagem anterior que sobra após a transição de entrada desta —
///   assim, no máximo duas imagens ficam visíveis ao mesmo tempo.
class Timeline {
  const Timeline._({
    required this.fps,
    required this.clips,
    required this.totalFrames,
  });

  factory Timeline.build(List<ImageItem> images, {required int fps}) {
    assert(fps > 0);
    final clips = <TimelineClip>[];
    var cursor = 0; // fim da imagem anterior (exclusivo)
    for (var i = 0; i < images.length; i++) {
      final image = images[i];
      final duration = math.max(1, msToFrames(image.durationMs, fps));

      var requested = 0;
      var effective = 0;
      if (i > 0 && image.transition != TransitionType.none) {
        requested = math.max(0, msToFrames(image.transitionDurationMs, fps));
        final previous = clips[i - 1];
        final previousFree =
            previous.durationFrames - previous.transitionFrames;
        effective = math.min(requested, math.min(previousFree, duration));
      }

      final start = cursor - effective;
      clips.add(
        TimelineClip(
          index: i,
          imageId: image.id,
          startFrame: start,
          durationFrames: duration,
          transition: effective > 0 ? image.transition : TransitionType.none,
          transitionFrames: effective,
          requestedTransitionFrames: requested,
        ),
      );
      cursor = start + duration;
    }
    return Timeline._(
      fps: fps,
      clips: List.unmodifiable(clips),
      totalFrames: cursor,
    );
  }

  final int fps;
  final List<TimelineClip> clips;
  final int totalFrames;

  int get totalMs => framesToMs(totalFrames, fps);
  bool get isEmpty => clips.isEmpty;

  TimelineClip? clipById(String imageId) {
    for (final clip in clips) {
      if (clip.imageId == imageId) return clip;
    }
    return null;
  }

  /// Estado de exibição em [frame] (limitado ao intervalo da timeline).
  TimelineFrameState? stateAt(int frame) {
    if (clips.isEmpty) return null;
    final f = frame.clamp(0, totalFrames - 1);
    // A imagem que entra fica por cima, então procuramos de trás para frente.
    for (var i = clips.length - 1; i >= 0; i--) {
      final clip = clips[i];
      if (f < clip.startFrame || f >= clip.endFrame) continue;
      if (i > 0 && f < clip.transitionEndFrame) {
        return TimelineFrameState(
          clipIndex: i,
          previousClipIndex: i - 1,
          transitionProgress: (f - clip.startFrame) / clip.transitionFrames,
        );
      }
      return TimelineFrameState(clipIndex: i);
    }
    return TimelineFrameState(clipIndex: clips.length - 1);
  }
}
