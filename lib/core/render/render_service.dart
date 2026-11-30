import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../audio/audio_plan.dart';
import '../services/app_paths.dart';
import '../services/ffmpeg/ffmpeg_locator.dart';
import '../services/ffmpeg/media_info_service.dart';
import '../services/project_repository.dart';
import '../timeline/timeline.dart';
import '../utils/slugify.dart';
import 'ffmpeg_command_builder.dart';
import 'split_planner.dart';

enum RenderStage {
  preparing('Preparando…'),
  rendering('Renderizando vídeo'),
  splitting('Dividindo em partes'),
  finishing('Finalizando arquivos'),
  verifying('Verificando');

  const RenderStage(this.label);

  final String label;
}

class RenderProgress {
  const RenderProgress({
    required this.stage,
    required this.fraction,
    required this.elapsed,
    this.frame,
    this.totalFrames,
  });

  final RenderStage stage;

  /// 0–1 do trabalho total.
  final double fraction;
  final Duration elapsed;
  final int? frame;
  final int? totalFrames;

  /// Estimativa simples do tempo restante.
  Duration? get remaining {
    if (fraction < 0.03 || elapsed.inMilliseconds < 1500) return null;
    final total = elapsed.inMilliseconds / fraction;
    return Duration(milliseconds: (total - elapsed.inMilliseconds).round());
  }
}

class RenderResult {
  const RenderResult({
    required this.folder,
    required this.files,
    required this.elapsed,
    required this.split,
  });

  final String folder;
  final List<String> files;
  final Duration elapsed;
  final SplitPlan split;
}

class RenderCancelledException implements Exception {
  const RenderCancelledException();

  @override
  String toString() => 'Exportação cancelada.';
}

class RenderException implements Exception {
  const RenderException(this.message, [this.details]);

  final String message;

  /// Saída de erro do FFmpeg (últimas linhas), para diagnóstico.
  final String? details;

  @override
  String toString() => details == null ? message : '$message\n$details';
}

/// Sinal de cancelamento compartilhado entre a interface e o render.
class CancelToken {
  bool _cancelled = false;
  final _listeners = <void Function()>[];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final l in List.of(_listeners)) {
      l();
    }
  }

  void Function() listen(void Function() listener) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }
}

/// Executa o pipeline completo de exportação com FFmpeg.
///
/// 1. vídeo mestre com a timeline inteira (`master.mkv`, áudio PCM);
/// 2. divisão do vídeo nos keyframes forçados (cópia, sem reencodar);
/// 3. cada parte recebe o áudio do mestre cortado por amostra (AAC);
/// 4. verificação de frames e formato com o FFprobe.
///
/// Os arquivos temporários ficam em `output/.render-*` e são sempre
/// removidos; em caso de erro ou cancelamento, nenhuma parte incompleta
/// permanece na pasta de saída.
class RenderService {
  RenderService(this._media, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final MediaInfoService _media;
  final DateTime Function() _clock;

  Future<RenderResult> render(
    LoadedProject session, {
    required void Function(RenderProgress) onProgress,
    required CancelToken cancel,
    RenderQuality quality = RenderQuality.standard,
  }) async {
    final watch = Stopwatch()..start();
    void report(RenderStage stage, double fraction, {int? frame, int? total}) =>
        onProgress(
          RenderProgress(
            stage: stage,
            fraction: fraction.clamp(0, 1),
            elapsed: watch.elapsed,
            frame: frame,
            totalFrames: total,
          ),
        );
    report(RenderStage.preparing, 0);

    final tools = await _media.tools();
    if (tools == null) {
      throw const RenderException(
        'FFmpeg não encontrado. Ele é necessário para gerar os vídeos.',
      );
    }
    final inputs = await _prepare(session);
    final project = session.project;
    final fps = project.canvas.fps;
    final total = inputs.timeline.totalFrames;

    final layout = session.layout;
    final stamp = _stamp(_clock());
    final tmp = Directory(p.join(layout.outputDir, '.render-$stamp'));
    final outDir = Directory(
      p.join(layout.outputDir, '${slugify(project.name)}-$stamp'),
    );
    await tmp.create(recursive: true);

    var success = false;
    try {
      // 1. Vídeo mestre
      final graph = File(p.join(tmp.path, 'graph.txt'));
      await graph.writeAsString(FfmpegCommandBuilder.filterGraph(inputs));
      final master = p.join(tmp.path, 'master.mkv');
      report(RenderStage.rendering, 0.01, frame: 0, total: total);
      await _run(
        tools,
        tools.ffmpeg,
        FfmpegCommandBuilder.masterArgs(
          inputs,
          graphPath: graph.path,
          outputPath: master,
          quality: quality,
        ),
        cancel: cancel,
        failure: 'Falha ao renderizar o vídeo.',
        onStdoutLine: (line) {
          if (!line.startsWith('frame=')) return;
          final frame = int.tryParse(line.substring(6).trim());
          if (frame != null) {
            report(
              RenderStage.rendering,
              0.01 + 0.89 * frame / total,
              frame: frame,
              total: total,
            );
          }
        },
      );

      // 2. Divisão do vídeo
      report(RenderStage.splitting, 0.91);
      final split = inputs.split;
      await _run(
        tools,
        tools.ffmpeg,
        FfmpegCommandBuilder.splitArgs(
          masterPath: master,
          cutFrames: split.cutFrames,
          outputPattern: p.join(tmp.path, 'v%02d.mp4'),
          singleOutput: p.join(tmp.path, 'v00.mp4'),
        ),
        cancel: cancel,
        failure: 'Falha ao dividir o vídeo.',
      );

      // 3. Áudio por parte
      await outDir.create(recursive: true);
      final slug = slugify(project.name);
      final n = split.count;
      final files = <String>[];
      for (var i = 0; i < n; i++) {
        report(RenderStage.finishing, 0.92 + 0.06 * i / n);
        final name = n == 1
            ? '$slug.mp4'
            : '$slug-parte-${_two(i + 1)}-de-${_two(n)}.mp4';
        final output = p.join(outDir.path, name);
        await _run(
          tools,
          tools.ffmpeg,
          FfmpegCommandBuilder.partArgs(
            videoPath: p.join(tmp.path, 'v${_two(i)}.mp4'),
            masterPath: master,
            range: split.segments[i],
            fps: fps,
            outputPath: output,
          ),
          cancel: cancel,
          failure: 'Falha ao finalizar a parte ${i + 1}.',
        );
        files.add(output);
      }

      // 4. Verificação
      report(RenderStage.verifying, 0.99);
      for (var i = 0; i < n; i++) {
        final info = await _media.verifyOutput(files[i]);
        final expected = split.segments[i].frames;
        if (info == null ||
            info.videoFrames != expected ||
            info.pixFmt != 'yuv420p') {
          throw RenderException(
            'A parte ${i + 1} não passou na verificação '
            '(esperado $expected frames yuv420p, obtido '
            '${info?.videoFrames ?? '?'} ${info?.pixFmt ?? ''}).',
          );
        }
      }

      success = true;
      report(RenderStage.verifying, 1);
      return RenderResult(
        folder: outDir.path,
        files: files,
        elapsed: watch.elapsed,
        split: split,
      );
    } finally {
      await _deleteQuietly(tmp);
      if (!success) await _deleteQuietly(outDir);
    }
  }

  /// Valida arquivos e resolve tudo o que o construtor de comandos precisa.
  Future<RenderInputs> _prepare(LoadedProject session) async {
    final project = session.project;
    final layout = session.layout;
    if (project.images.isEmpty) {
      throw const RenderException('Adicione pelo menos uma imagem.');
    }
    final missing = <String>[];
    String resolve(String rel) {
      final abs = layout.resolve(rel);
      if (!File(abs).existsSync()) missing.add(p.basename(rel));
      return abs;
    }

    final imagePaths = {for (final i in project.images) i.id: resolve(i.path)};
    final overlayPaths = {
      for (final o in project.overlays) o.id: resolve(o.path),
    };
    final audio = project.audio;
    final audioPath = audio == null ? null : resolve(audio.path);
    if (missing.isNotEmpty) {
      throw RenderException(
        'Arquivos do projeto não encontrados: ${missing.join(', ')}.',
      );
    }

    final sizes = <String, (int, int)>{};
    for (final image in project.images) {
      if (image.sourceWidth != null && image.sourceHeight != null) {
        sizes[image.id] = (image.sourceWidth!, image.sourceHeight!);
      } else {
        final size = await _media.imageSize(imagePaths[image.id]!);
        if (size == null) {
          throw RenderException(
            'Não foi possível ler a imagem ${p.basename(image.path)}.',
          );
        }
        sizes[image.id] = size;
      }
    }

    final timeline = Timeline.build(project.images, fps: project.canvas.fps);
    AudioPlan? plan;
    if (audio != null) {
      final duration =
          audio.sourceDurationMs ??
          (await _media.audioInfo(audioPath!))?.durationMs;
      if (duration == null) {
        throw RenderException('Não foi possível ler a música ${audio.name}.');
      }
      plan = AudioPlan.from(
        audio,
        sourceDurationMs: duration,
        projectTotalMs: timeline.totalMs,
      );
    }
    final maxFrames = msToFrames(
      project.export.maxSegmentDurationMs,
      project.canvas.fps,
    );
    return RenderInputs(
      project: project,
      timeline: timeline,
      split: SplitPlanner.plan(timeline, maxFrames: maxFrames),
      imagePaths: imagePaths,
      imageSizes: sizes,
      overlayPaths: overlayPaths,
      audioPath: audioPath,
      audioPlan: plan,
    );
  }

  /// Executa um processo do FFmpeg, com cancelamento e captura de erros.
  Future<void> _run(
    FfmpegTools tools,
    String executable,
    List<String> args, {
    required CancelToken cancel,
    required String failure,
    void Function(String line)? onStdoutLine,
  }) async {
    if (cancel.isCancelled) throw const RenderCancelledException();
    final process = await Process.start(executable, args);
    final errors = <String>[];
    final stdoutDone = process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) => onStdoutLine?.call(line))
        .asFuture<void>();
    final stderrDone = process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          errors.add(line);
          if (errors.length > 40) errors.removeAt(0);
        })
        .asFuture<void>();

    var killedByCancel = false;
    final unlisten = cancel.listen(() async {
      killedByCancel = true;
      // Encerramento limpo ('q'); se não responder, mata o processo.
      try {
        process.stdin.write('q');
        await process.stdin.flush();
      } catch (_) {}
      await Future.any([
        process.exitCode,
        Future<void>.delayed(const Duration(seconds: 3)),
      ]);
      process.kill();
    });

    final code = await process.exitCode;
    unlisten();
    await Future.wait([stdoutDone, stderrDone]).catchError((_) => <void>[]);
    if (killedByCancel || cancel.isCancelled) {
      throw const RenderCancelledException();
    }
    if (code != 0) {
      throw RenderException(
        failure,
        errors.isEmpty
            ? 'FFmpeg terminou com código $code.'
            : errors.join('\n'),
      );
    }
  }

  static Future<void> _deleteQuietly(Directory dir) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        if (await dir.exists()) await dir.delete(recursive: true);
        return;
      } on FileSystemException {
        // Arquivo ainda preso pelo processo recém-encerrado.
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String _stamp(DateTime t) =>
      '${t.year}${_two(t.month)}${_two(t.day)}-'
      '${_two(t.hour)}${_two(t.minute)}${_two(t.second)}';
}

/// Garante a pasta de saída do projeto.
Future<void> ensureOutputDir(ProjectLayout layout) =>
    Directory(layout.outputDir).create(recursive: true);
