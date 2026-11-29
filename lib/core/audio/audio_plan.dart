import 'dart:math' as math;

import '../models/audio_track.dart';

/// Como a música se distribui na timeline global.
///
/// É a única fonte da verdade para o preview (posição/volume a cada
/// instante) e para o render (filtro FFmpeg), garantindo que os dois soem
/// iguais.
///
/// Regras:
/// * O **trecho** é `[início, fim)` do arquivo (fim opcional = fim do arquivo).
/// * Com **repetição**, o trecho se repete para cobrir o vídeo.
/// * **Terminar com o vídeo** ligado: a música termina — com fade-out — no
///   instante exato em que o vídeo acaba.
///   Desligado: respeita o fim natural do trecho; com repetição, só
///   repetições completas são tocadas (o resto do vídeo fica em silêncio).
/// * Nunca ultrapassa o fim do vídeo.
class AudioPlan {
  const AudioPlan._({
    required this.segmentStartMs,
    required this.segmentEndMs,
    required this.audioEndMs,
    required this.fadeInMs,
    required this.fadeOutMs,
    required this.fadeOutEndMs,
    required this.loop,
    required this.volume,
    required this.projectTotalMs,
  });

  factory AudioPlan.from(
    AudioTrack track, {
    required int sourceDurationMs,
    required int projectTotalMs,
  }) {
    final total = math.max(0, projectTotalMs);
    final source = math.max(1, sourceDurationMs);
    final segEnd = math
        .min(track.endOffsetMs ?? source, source)
        .clamp(1, source);
    final segStart = track.startOffsetMs
        .clamp(0, math.max(0, segEnd - 100))
        .toInt();
    final segLen = math.max(1, segEnd - segStart);

    // Fim natural da música (sem cortar no vídeo).
    final int naturalEnd;
    if (!track.loop) {
      naturalEnd = segLen;
    } else if (track.trimToProject) {
      naturalEnd = total;
    } else {
      naturalEnd = math.max(1, total ~/ segLen) * segLen;
    }
    final audioEnd = math.min(naturalEnd, total);
    // Com "terminar com o vídeo", o fade-out termina onde o áudio para.
    final fadeOutEnd = track.trimToProject ? audioEnd : naturalEnd;

    // Fades nunca maiores que o áudio audível; se somados passam, dividem.
    var fadeIn = track.fadeInMs.clamp(0, audioEnd).toInt();
    var fadeOut = track.fadeOutMs.clamp(0, fadeOutEnd).toInt();
    if (fadeIn + fadeOut > fadeOutEnd && fadeOutEnd > 0) {
      final k = fadeOutEnd / (fadeIn + fadeOut);
      fadeIn = (fadeIn * k).floor();
      fadeOut = (fadeOut * k).floor();
    }

    return AudioPlan._(
      segmentStartMs: segStart,
      segmentEndMs: segEnd,
      audioEndMs: audioEnd,
      fadeInMs: fadeIn,
      fadeOutMs: fadeOut,
      fadeOutEndMs: fadeOutEnd,
      loop: track.loop,
      volume: track.volume,
      projectTotalMs: total,
    );
  }

  /// Trecho usado do arquivo original.
  final int segmentStartMs;
  final int segmentEndMs;

  /// Instante da timeline em que a música para (≤ duração do vídeo).
  final int audioEndMs;

  final int fadeInMs;
  final int fadeOutMs;

  /// Instante em que o fade-out termina. Pode passar de [audioEndMs] quando
  /// a música é cortada antes do fim natural (o corte é seco).
  final int fadeOutEndMs;

  final bool loop;
  final double volume;
  final int projectTotalMs;

  int get segmentLengthMs => segmentEndMs - segmentStartMs;

  /// Quantas vezes o trecho começa dentro do vídeo.
  int get repetitions =>
      audioEndMs <= 0 ? 0 : (audioEndMs / segmentLengthMs).ceil();

  /// A música é cortada antes do fade-out terminar?
  bool get cutBeforeFadeEnds => fadeOutEndMs > audioEndMs;

  /// Silêncio no fim do vídeo (música mais curta, sem repetição).
  int get trailingSilenceMs => math.max(0, projectTotalMs - audioEndMs);

  /// Posição no arquivo original no instante [t] da timeline, ou `null`
  /// se não houver música tocando.
  int? sourcePositionAt(int t) {
    if (t < 0 || t >= audioEndMs) return null;
    return segmentStartMs + (t % segmentLengthMs);
  }

  /// Número da repetição em [t] (0 = primeira passagem).
  int loopIndexAt(int t) => t <= 0 ? 0 : t ~/ segmentLengthMs;

  /// Ganho em [t]: volume × fade-in × fade-out (0 fora do áudio).
  double gainAt(int t) {
    if (t < 0 || t >= audioEndMs) return 0;
    var g = volume;
    if (fadeInMs > 0 && t < fadeInMs) g *= t / fadeInMs;
    final fadeStart = fadeOutEndMs - fadeOutMs;
    if (fadeOutMs > 0 && t >= fadeStart) {
      g *= ((fadeOutEndMs - t) / fadeOutMs).clamp(0.0, 1.0);
    }
    return g;
  }

  /// Filtro FFmpeg equivalente, produzindo exatamente [projectTotalMs] de
  /// áudio estéreo 48 kHz (silêncio onde não há música).
  String ffmpegFilter({required int inputIndex, required String outLabel}) {
    String s(int ms) => (ms / 1000).toStringAsFixed(3);
    final parts = <String>[
      'aformat=sample_rates=48000:channel_layouts=stereo',
      'atrim=start=${s(segmentStartMs)}:end=${s(segmentEndMs)}',
      'asetpts=PTS-STARTPTS',
      if (repetitions > 1) 'aloop=loop=-1:size=2147483647',
      'atrim=duration=${s(audioEndMs)}',
      'asetpts=PTS-STARTPTS',
      if (fadeInMs > 0) 'afade=t=in:st=0:d=${s(fadeInMs)}',
      if (fadeOutMs > 0)
        'afade=t=out:st=${s(fadeOutEndMs - fadeOutMs)}:d=${s(fadeOutMs)}',
      'volume=${volume.toStringAsFixed(3)}',
      'apad=whole_dur=${s(projectTotalMs)}',
    ];
    return '[$inputIndex:a]${parts.join(',')}[$outLabel]';
  }
}
