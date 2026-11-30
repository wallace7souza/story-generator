import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/render/ffmpeg_command_builder.dart';
import 'package:story_generator/core/render/render_service.dart';
import 'package:story_generator/core/services/app_paths.dart';
import 'package:story_generator/core/services/ffmpeg/ffmpeg_locator.dart';
import 'package:story_generator/core/services/ffmpeg/media_info_service.dart';
import 'package:story_generator/core/services/project_repository.dart';

/// Renderização real com FFmpeg (ignorado sem FFmpeg instalado).
///
/// Canvas reduzido (180×320) para o teste ser rápido; a geometria é a mesma
/// do 1080×1920.
Future<void> main() async {
  final tools = await FfmpegLocator().locate();
  final skip = tools == null ? 'FFmpeg não encontrado nesta máquina' : null;

  late Directory root;
  late ProjectRepository repo;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sg_render_');
    final paths = AppPaths(p.join(root.path, 'StoryGenerator'));
    await paths.ensureCreated();
    repo = ProjectRepository(paths: paths);
  });
  tearDown(() async => root.delete(recursive: true));

  Future<void> ff(List<String> args) async {
    final r = await Process.run(tools!.ffmpeg, ['-v', 'error', '-y', ...args]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
  }

  /// Projeto: vermelho (cover) → azul paisagem (contain, fade) → verde
  /// (slide), overlay branco 50% entre 1 s e 2 s, música de 3 s em loop.
  Future<LoadedProject> buildProject({int maxSegmentMs = 2000}) async {
    final loaded = await repo.create('Teste Render');
    final assets = loaded.layout;
    String abs(String rel) => assets.resolve(rel);
    await ff([
      '-f',
      'lavfi',
      '-i',
      'color=red:s=90x160',
      '-frames:v',
      '1',
      abs('assets/images/red.png'),
    ]);
    await ff([
      '-f',
      'lavfi',
      '-i',
      'color=blue:s=320x180',
      '-frames:v',
      '1',
      abs('assets/images/blue.jpg'),
    ]);
    await ff([
      '-f',
      'lavfi',
      '-i',
      'color=0x00FF00:s=180x320',
      '-frames:v',
      '1',
      abs('assets/images/green.webp'),
    ]);
    await ff([
      '-f',
      'lavfi',
      '-i',
      'color=white:s=40x40',
      '-frames:v',
      '1',
      abs('assets/overlays/white.png'),
    ]);
    await ff([
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:duration=3',
      abs('assets/audio/tone.mp3'),
    ]);

    final project = loaded.project.copyWith(
      canvas: const CanvasSettings(width: 180, height: 320, fps: 30),
      export: ExportSettings(maxSegmentDurationMs: maxSegmentMs),
      images: const [
        ImageItem(
          id: 'r',
          path: 'assets/images/red.png',
          durationMs: 2000,
          sourceWidth: 90,
          sourceHeight: 160,
        ),
        ImageItem(
          id: 'b',
          path: 'assets/images/blue.jpg',
          durationMs: 2000,
          transition: TransitionType.fade,
          transitionDurationMs: 500,
          fitMode: FitMode.contain,
          sourceWidth: 320,
          sourceHeight: 180,
        ),
        ImageItem(
          id: 'g',
          path: 'assets/images/green.webp',
          durationMs: 2000,
          transition: TransitionType.slideLeft,
          transitionDurationMs: 500,
        ),
      ],
      overlays: const [
        OverlayItem(
          id: 'o',
          path: 'assets/overlays/white.png',
          width: 40,
          height: 40,
          x: 90,
          y: 40,
          opacity: 0.5,
          startMs: 1000,
          endMs: 3000,
        ),
      ],
      audio: () => const AudioTrack(
        id: 'a',
        path: 'assets/audio/tone.mp3',
        sourceDurationMs: 3000,
      ),
    );
    await repo.save(loaded.directory, project);
    return LoadedProject(project: project, directory: loaded.directory);
  }

  /// Pixel RGB de um frame [n] de um vídeo.
  Future<(int, int, int)> pixel(String video, int n, int x, int y) async {
    final r = await Process.run(tools!.ffmpeg, [
      '-v',
      'error',
      '-i',
      video,
      '-vf',
      'select=eq(n\\,$n)',
      '-frames:v',
      '1',
      '-f',
      'rawvideo',
      '-pix_fmt',
      'rgb24',
      '-',
    ], stdoutEncoding: null);
    final bytes = r.stdout as Uint8List;
    final i = (y * 180 + x) * 3;
    return (bytes[i], bytes[i + 1], bytes[i + 2]);
  }

  void expectColor(
    (int, int, int) actual,
    (int, int, int) expected, {
    int tol = 24,
  }) {
    expect(
      (actual.$1 - expected.$1).abs(),
      lessThanOrEqualTo(tol),
      reason: '$actual ≠ $expected',
    );
    expect(
      (actual.$2 - expected.$2).abs(),
      lessThanOrEqualTo(tol),
      reason: '$actual ≠ $expected',
    );
    expect(
      (actual.$3 - expected.$3).abs(),
      lessThanOrEqualTo(tol),
      reason: '$actual ≠ $expected',
    );
  }

  test(
    'exporta partes exatas, contínuas, com composição correta',
    () async {
      final session = await buildProject();
      final media = MediaInfoService(FfmpegLocator());
      final stages = <RenderStage>{};
      final result = await RenderService(media).render(
        session,
        onProgress: (pr) => stages.add(pr.stage),
        cancel: CancelToken(),
        quality: RenderQuality.fast,
      );

      // Timeline: 60 + 60 − 15 + 60 − 15 = 150 frames (5 s); limite 60 frames.
      expect(result.split.segments.fold<int>(0, (s, x) => s + x.frames), 150);
      expect(result.files, hasLength(result.split.count));
      expect(result.split.count, greaterThanOrEqualTo(3));
      for (final (i, file) in result.files.indexed) {
        final info = (await media.verifyOutput(file))!;
        final expected = result.split.segments[i].frames;
        expect(info.videoFrames, expected, reason: p.basename(file));
        expect(info.videoFrames, lessThanOrEqualTo(60));
        expect(info.pixFmt, 'yuv420p');
        expect(info.audioMs, closeTo(expected * 1000 / 30, 25));
      }
      expect(stages, containsAll(RenderStage.values));
      expect(
        p.basename(result.files.first),
        startsWith('teste-render-parte-01-de-'),
      );
      // Temporários removidos.
      final leftovers = Directory(
        session.layout.outputDir,
      ).listSync().where((e) => p.basename(e.path).startsWith('.render-'));
      expect(leftovers, isEmpty);

      // Cortes entre imagens: logo após o fade (60) e após o slide (105).
      expect(result.split.cutFrames, [60, 105]);

      final first = result.files[0];
      final second = result.files[1];
      // t=0,5 s: vermelho em "cover" preenchendo tudo.
      expectColor(await pixel(first, 15, 10, 300), (255, 0, 0));
      // Frame 52: fade vermelho→azul com progresso 7/15, igual ao preview.
      const progress = 7 / 15;
      expectColor(await pixel(first, 52, 90, 160), (
        (255 * (1 - progress)).round(),
        0,
        (255 * progress).round(),
      ));
      // Parte 2, frame 5 (global 65 ≈ 2,17 s): azul em "contain" → faixa
      // preta no topo, azul no centro; overlay branco 50% sobre o preto.
      expectColor(await pixel(second, 5, 5, 5), (0, 0, 0));
      expectColor(await pixel(second, 5, 90, 160), (0, 0, 255));
      expectColor(await pixel(second, 5, 90, 40), (128, 128, 128), tol: 30);
      // Parte 3, frame 25 (global 130 ≈ 4,33 s): o overlay já terminou (3 s).
      expectColor(await pixel(result.files[2], 25, 90, 40), (
        0,
        255,
        0,
      ), tol: 30);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'vídeo dentro do limite gera um único arquivo com nome simples',
    () async {
      final session = await buildProject(maxSegmentMs: 60000);
      final result = await RenderService(MediaInfoService(FfmpegLocator()))
          .render(
            session,
            onProgress: (_) {},
            cancel: CancelToken(),
            quality: RenderQuality.fast,
          );
      expect(result.files.map(p.basename), ['teste-render.mp4']);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'cancelar interrompe o FFmpeg e não deixa arquivos',
    () async {
      final session = await buildProject();
      final cancel = CancelToken();
      final future = RenderService(MediaInfoService(FfmpegLocator())).render(
        session,
        onProgress: (pr) {
          if (pr.stage == RenderStage.rendering) cancel.cancel();
        },
        cancel: cancel,
        quality: RenderQuality.high,
      );
      await expectLater(future, throwsA(isA<RenderCancelledException>()));
      expect(Directory(session.layout.outputDir).listSync(), isEmpty);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('arquivo ausente gera erro claro antes de chamar o FFmpeg', () async {
    final session = await buildProject();
    await File(session.layout.resolve('assets/images/blue.jpg')).delete();
    await expectLater(
      RenderService(
        MediaInfoService(FfmpegLocator()),
      ).render(session, onProgress: (_) {}, cancel: CancelToken()),
      throwsA(
        isA<RenderException>().having(
          (e) => e.message,
          'message',
          contains('blue.jpg'),
        ),
      ),
    );
  }, skip: skip);
}
