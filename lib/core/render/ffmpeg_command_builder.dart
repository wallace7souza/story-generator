import 'dart:math' as math;

import '../audio/audio_plan.dart';
import '../composition/composition.dart';
import '../models/models.dart';
import '../timeline/timeline.dart';
import 'split_planner.dart';

/// Qualidade de codificação do vídeo final.
enum RenderQuality {
  high('Alta', 'slow', 17),
  standard('Padrão', 'medium', 19),
  fast('Rápida', 'veryfast', 21);

  const RenderQuality(this.label, this.preset, this.crf);

  final String label;
  final String preset;
  final int crf;
}

/// Tudo o que o render precisa saber, já resolvido em caminhos absolutos.
class RenderInputs {
  const RenderInputs({
    required this.project,
    required this.timeline,
    required this.split,
    required this.imagePaths,
    required this.imageSizes,
    required this.overlayPaths,
    this.audioPath,
    this.audioPlan,
  });

  final Project project;
  final Timeline timeline;
  final SplitPlan split;

  /// Caminho absoluto de cada imagem, por id.
  final Map<String, String> imagePaths;

  /// Dimensões originais de cada imagem, por id.
  final Map<String, (int, int)> imageSizes;
  final Map<String, String> overlayPaths;
  final String? audioPath;
  final AudioPlan? audioPlan;
}

/// Monta os comandos do FFmpeg (validados em `docs/render-pipeline.md`).
///
/// Tudo é calculado em frames inteiros; tempos em segundos são truncados ao
/// microssegundo para que o FFmpeg escolha sempre o frame exato.
abstract final class FfmpegCommandBuilder {
  static String seconds(int frames, int fps) =>
      ((frames * 1000000) ~/ fps / 1000000).toStringAsFixed(6);

  static String _ms(int ms) => (ms / 1000).toStringAsFixed(6);

  static String xfadeName(TransitionType t) => switch (t) {
    TransitionType.fade || TransitionType.none => 'fade',
    TransitionType.dissolve => 'dissolve',
    TransitionType.slideLeft => 'slideleft',
    TransitionType.slideRight => 'slideright',
    TransitionType.slideUp => 'slideup',
    TransitionType.slideDown => 'slidedown',
  };

  /// Argumentos de entrada (`-i ...`) na mesma ordem usada pelo grafo:
  /// imagens, overlays visíveis, música.
  static List<String> inputArgs(RenderInputs r) {
    final fps = r.project.canvas.fps;
    final args = <String>[];
    for (final (i, image) in r.project.images.indexed) {
      final clip = r.timeline.clips[i];
      args.addAll([
        '-loop',
        '1',
        '-framerate',
        '$fps',
        '-t',
        seconds(clip.durationFrames + 1, fps),
        '-i',
        r.imagePaths[image.id]!,
      ]);
    }
    for (final overlay in _visibleOverlays(r)) {
      args.addAll([
        '-loop',
        '1',
        '-framerate',
        '$fps',
        '-t',
        seconds(r.timeline.totalFrames + 1, fps),
        '-i',
        r.overlayPaths[overlay.id]!,
      ]);
    }
    if (r.audioPath != null && r.audioPlan != null) {
      args.addAll(['-i', r.audioPath!]);
    }
    return args;
  }

  static List<OverlayItem> _visibleOverlays(RenderInputs r) => [
    for (final o in r.project.overlays)
      if (o.startMs < r.timeline.totalMs &&
          o.effectiveEndMs(r.timeline.totalMs) > o.startMs &&
          o.opacity > 0 &&
          o.width * o.zoom >= 1 &&
          o.height * o.zoom >= 1)
        o,
  ];

  /// Grafo de filtros completo, gravado em arquivo (`-/filter_complex`).
  static String filterGraph(RenderInputs r) {
    final canvas = r.project.canvas;
    final fps = canvas.fps;
    final cw = canvas.width;
    final ch = canvas.height;
    final lines = <String>[];

    // 1. Cada imagem composta no canvas (só a parte visível é escalada).
    for (final (i, image) in r.project.images.indexed) {
      final frames = r.timeline.clips[i].durationFrames;
      final (sw, sh) = r.imageSizes[image.id]!;
      final rect = Composition.imageRect(
        canvas: canvas,
        image: image,
        sourceWidth: sw.toDouble(),
        sourceHeight: sh.toDouble(),
      );
      final bg = 'color=c=black:s=${cw}x$ch:r=$fps,trim=end_frame=$frames';
      final layer = _visibleLayer(rect, sw, sh, cw, ch);
      if (layer == null) {
        lines.add('$bg,format=yuv420p,setsar=1,settb=AVTB[v$i];');
        continue;
      }
      lines
        ..add('$bg,format=yuv420p[bg$i];')
        ..add(
          '[$i:v]crop=${layer.cropW}:${layer.cropH}:${layer.cropX}:${layer.cropY},'
          'scale=${layer.outW}:${layer.outH}:flags=lanczos,format=rgba[im$i];',
        )
        ..add(
          '[bg$i][im$i]overlay=x=${layer.x}:y=${layer.y}:eof_action=repeat:format=auto,'
          'format=yuv420p,setsar=1,trim=end_frame=$frames,setpts=PTS-STARTPTS,'
          'settb=AVTB[v$i];',
        );
    }

    // 2. Transições (xfade) ou trocas secas (concat).
    var acc = 'v0';
    for (var i = 1; i < r.project.images.length; i++) {
      final clip = r.timeline.clips[i];
      final out = 'x$i';
      if (clip.hasTransition) {
        lines.add(
          '[$acc][v$i]xfade=transition=${xfadeName(clip.transition)}:'
          'duration=${seconds(clip.transitionFrames, fps)}:'
          'offset=${seconds(clip.startFrame, fps)}[$out];',
        );
      } else {
        lines.add('[$acc][v$i]concat=n=2:v=1:a=0[$out];');
      }
      acc = out;
    }

    // 3. Overlays na timeline global (o último da lista fica por cima).
    var input = r.project.images.length;
    for (final (k, o) in _visibleOverlays(r).indexed) {
      final rect = Composition.overlayRect(o);
      final w = rect.width.round().clamp(1, 8192);
      final h = rect.height.round().clamp(1, 8192);
      final end = o.effectiveEndMs(r.timeline.totalMs);
      final out = 'o$k';
      lines
        ..add(
          '[$input:v]scale=$w:$h:flags=lanczos,format=rgba,'
          'colorchannelmixer=aa=${o.opacity.toStringAsFixed(4)}[ov$k];',
        )
        ..add(
          '[$acc][ov$k]overlay=x=${rect.left.round()}:y=${rect.top.round()}:'
          "enable='gte(t,${_ms(o.startMs)})*lt(t,${_ms(end)})':"
          'eof_action=repeat:format=auto[$out];',
        );
      acc = out;
      input++;
    }

    // 4. Saída de vídeo: yuv420p em faixa limitada (tv), duração exata.
    lines.add(
      '[$acc]scale=out_range=tv,format=yuv420p,'
      'trim=end_frame=${r.timeline.totalFrames}[vout];',
    );

    // 5. Áudio: plano da música ou silêncio com a duração do vídeo.
    if (r.audioPath != null && r.audioPlan != null) {
      lines.add(r.audioPlan!.ffmpegFilter(inputIndex: input, outLabel: 'aout'));
    } else {
      lines.add(
        'anullsrc=r=48000:cl=stereo,'
        'atrim=duration=${seconds(r.timeline.totalFrames, fps)}[aout]',
      );
    }
    return lines.join('\n');
  }

  /// Comando do vídeo mestre (H.264 com IDR nos cortes + áudio PCM).
  static List<String> masterArgs(
    RenderInputs r, {
    required String graphPath,
    required String outputPath,
    RenderQuality quality = RenderQuality.standard,
  }) {
    final fps = r.project.canvas.fps;
    final cuts = r.split.cutFrames;
    return [
      '-hide_banner',
      '-loglevel',
      'error',
      '-y',
      '-progress',
      'pipe:1',
      '-nostats',
      ...inputArgs(r),
      '-/filter_complex',
      graphPath,
      '-map',
      '[vout]',
      '-map',
      '[aout]',
      '-c:v',
      'libx264',
      '-preset',
      quality.preset,
      '-crf',
      '${quality.crf}',
      '-profile:v',
      'high',
      '-pix_fmt',
      'yuv420p',
      '-color_range',
      'tv',
      '-colorspace',
      'bt709',
      '-color_primaries',
      'bt709',
      '-color_trc',
      'bt709',
      '-r',
      '$fps',
      '-fps_mode',
      'cfr',
      if (cuts.isNotEmpty) ...[
        '-force_key_frames',
        'expr:${cuts.map((f) => 'eq(n,$f)').join('+')}',
        '-forced-idr',
        '1',
      ],
      '-c:a',
      'pcm_s16le',
      '-ar',
      '48000',
      '-ac',
      '2',
      '-frames:v',
      '${r.timeline.totalFrames}',
      outputPath,
    ];
  }

  /// Divide o vídeo do mestre nos keyframes forçados, sem reencodar.
  static List<String> splitArgs({
    required String masterPath,
    required List<int> cutFrames,
    required String outputPattern,
    required String singleOutput,
  }) => cutFrames.isEmpty
      ? [
          '-hide_banner',
          '-loglevel',
          'error',
          '-y',
          '-i',
          masterPath,
          '-map',
          '0:v',
          '-c:v',
          'copy',
          singleOutput,
        ]
      : [
          '-hide_banner',
          '-loglevel',
          'error',
          '-y',
          '-i',
          masterPath,
          '-map',
          '0:v',
          '-c:v',
          'copy',
          '-f',
          'segment',
          '-segment_frames',
          cutFrames.join(','),
          '-reset_timestamps',
          '1',
          '-segment_format',
          'mp4',
          outputPattern,
        ];

  /// Junta o vídeo de uma parte com o áudio do mestre cortado por amostra.
  static List<String> partArgs({
    required String videoPath,
    required String masterPath,
    required SegmentRange range,
    required int fps,
    required String outputPath,
  }) => [
    '-hide_banner',
    '-loglevel',
    'error',
    '-y',
    '-i',
    videoPath,
    '-i',
    masterPath,
    '-map',
    '0:v',
    '-map',
    '1:a',
    '-c:v',
    'copy',
    '-af',
    'atrim=start=${seconds(range.startFrame, fps)}:'
        'end=${seconds(range.endFrame, fps)},asetpts=PTS-STARTPTS',
    '-c:a',
    'aac',
    '-b:a',
    '192k',
    '-ar',
    '48000',
    '-movflags',
    '+faststart',
    outputPath,
  ];

  static _VisibleLayer? _visibleLayer(
    LayerRect rect,
    int sw,
    int sh,
    int cw,
    int ch,
  ) {
    final left = math.max(rect.left, 0.0);
    final top = math.max(rect.top, 0.0);
    final right = math.min(rect.right, cw.toDouble());
    final bottom = math.min(rect.bottom, ch.toDouble());
    if (right <= left || bottom <= top) return null;
    final scale = rect.width / sw;
    final cropX = ((left - rect.left) / scale).floor().clamp(0, sw - 1);
    final cropY = ((top - rect.top) / scale).floor().clamp(0, sh - 1);
    final cropR = ((right - rect.left) / scale).ceil().clamp(cropX + 1, sw);
    final cropB = ((bottom - rect.top) / scale).ceil().clamp(cropY + 1, sh);
    final cropW = cropR - cropX;
    final cropH = cropB - cropY;
    return _VisibleLayer(
      cropX: cropX,
      cropY: cropY,
      cropW: cropW,
      cropH: cropH,
      outW: math.max(1, (cropW * scale).round()),
      outH: math.max(1, (cropH * scale).round()),
      x: (rect.left + cropX * scale).round(),
      y: (rect.top + cropY * scale).round(),
    );
  }
}

class _VisibleLayer {
  const _VisibleLayer({
    required this.cropX,
    required this.cropY,
    required this.cropW,
    required this.cropH,
    required this.outW,
    required this.outH,
    required this.x,
    required this.y,
  });

  final int cropX;
  final int cropY;
  final int cropW;
  final int cropH;
  final int outW;
  final int outH;
  final int x;
  final int y;
}
