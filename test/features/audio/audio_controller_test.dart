import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/services/app_paths.dart';
import 'package:story_generator/core/services/ffmpeg/ffmpeg_locator.dart';
import 'package:story_generator/core/services/ffmpeg/media_info_service.dart';
import 'package:story_generator/features/audio/application/audio_controller.dart';
import 'package:story_generator/features/editor/application/selection.dart';
import 'package:story_generator/features/projects/application/project_providers.dart';

class _FakeMediaInfo extends MediaInfoService {
  _FakeMediaInfo({this.available = true}) : super(FfmpegLocator());

  final bool available;

  @override
  Future<AudioInfo?> audioInfo(String path) async =>
      available ? const AudioInfo(durationMs: 20000, codec: 'mp3') : null;

  @override
  Future<Waveform?> waveform(String path, {int buckets = 1200}) async => null;
}

void main() {
  group('FfmpegLocator', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('sg_ff_'));
    tearDown(() async => dir.delete(recursive: true));

    Future<void> fakeTools(String folder) async {
      final ext = Platform.isWindows ? '.exe' : '';
      await Directory(folder).create(recursive: true);
      await File(p.join(folder, 'ffmpeg$ext')).writeAsString('');
      await File(p.join(folder, 'ffprobe$ext')).writeAsString('');
    }

    test('prefere o FFmpeg embutido ao do PATH', () async {
      await fakeTools(p.join(dir.path, 'app', 'ffmpeg'));
      await fakeTools(p.join(dir.path, 'path-bin'));
      final tools = await FfmpegLocator(
        executableDir: p.join(dir.path, 'app'),
        environment: {'PATH': p.join(dir.path, 'path-bin')},
      ).locate();
      expect(tools!.source, 'embutido no aplicativo');
      expect(p.dirname(tools.ffmpeg), p.join(dir.path, 'app', 'ffmpeg'));
    });

    test('usa o PATH e retorna nulo quando não encontra', () async {
      await fakeTools(p.join(dir.path, 'bin'));
      final found = await FfmpegLocator(
        executableDir: p.join(dir.path, 'nada'),
        environment: {'PATH': p.join(dir.path, 'bin')},
      ).locate();
      expect(found!.source, 'PATH do sistema');

      final missing = await FfmpegLocator(
        executableDir: p.join(dir.path, 'nada'),
        environment: {'PATH': p.join(dir.path, 'vazio')},
      ).locate();
      expect(missing, isNull);
    });
  });

  group('AudioController', () {
    late Directory root;
    late ProviderContainer container;
    late AudioController audio;

    AudioTrack? current() => container.read(projectProvider)!.project.audio;

    Future<String> source(String name) async {
      final f = File(p.join(root.path, 'origem', name));
      await f.create(recursive: true);
      await f.writeAsBytes([1, 2, 3]);
      return f.path;
    }

    Future<void> setUpWith({bool ffprobe = true, int? fallback}) async {
      root = await Directory.systemTemp.createTemp('sg_audio_');
      final paths = AppPaths(p.join(root.path, 'StoryGenerator'));
      await paths.ensureCreated();
      container = ProviderContainer(
        overrides: [
          appPathsProvider.overrideWithValue(paths),
          mediaInfoProvider.overrideWithValue(
            _FakeMediaInfo(available: ffprobe),
          ),
          audioDurationFallbackProvider.overrideWithValue(
            (_) async => fallback,
          ),
        ],
      );
      await container.read(projectProvider.notifier).createProject('Áudio');
      container
          .read(projectProvider.notifier)
          .update(
            (p) => p.copyWith(
              images: const [
                ImageItem(id: 'a', path: 'a.png', durationMs: 32000),
              ],
            ),
          );
      audio = container.read(audioControllerProvider);
    }

    tearDown(() async {
      await container.read(projectProvider.notifier).flush();
      container.dispose();
      await root.delete(recursive: true);
    });

    test('importa, copia, lê a duração e seleciona', () async {
      await setUpWith();
      final track = await audio.importFile(await source('Minha Música.MP3'));
      expect(track.path, 'assets/audio/minha-musica.mp3');
      expect(track.name, 'Minha Música');
      expect(track.sourceDurationMs, 20000);
      expect(current()!.id, track.id);
      expect(container.read(audioSelectedProvider), isTrue);
      final layout = container.read(projectProvider)!.layout;
      expect(await File(layout.resolve(track.path)).exists(), isTrue);

      final plan = container.read(audioPlanProvider)!;
      expect(plan.audioEndMs, 32000);
      expect(plan.repetitions, 2);
    });

    test('sem FFprobe usa a duração do player do sistema', () async {
      await setUpWith(ffprobe: false, fallback: 15000);
      final track = await audio.importFile(await source('a.wav'));
      expect(track.sourceDurationMs, 15000);
    });

    test('formato inválido ou ilegível gera erro claro', () async {
      await setUpWith(ffprobe: false, fallback: null);
      expect(
        () async => audio.importFile(await source('a.ogg')),
        throwsA(isA<AudioImportException>()),
      );
      expect(
        () async => audio.importFile(await source('quebrado.mp3')),
        throwsA(isA<AudioImportException>()),
      );
      expect(current(), isNull);
    });

    test('trocar de música mantém volume, fades e repetição', () async {
      await setUpWith();
      await audio.importFile(await source('a.mp3'));
      audio.update((a) => a.copyWith(volume: 0.6, fadeInMs: 800, loop: false));
      final second = await audio.importFile(await source('b.m4a'));
      expect(second.volume, 0.6);
      expect(second.fadeInMs, 800);
      expect(second.loop, isFalse);
      expect(current()!.path, 'assets/audio/b.m4a');
    });

    test('setSegment limita ao arquivo e garante 0,5 s', () async {
      await setUpWith();
      await audio.importFile(await source('a.mp3'));
      audio.setSegment(startMs: -100, endMs: 999999);
      expect((current()!.startOffsetMs, current()!.endOffsetMs), (0, 20000));
      audio.setSegment(startMs: 10000, endMs: 10100);
      expect(current()!.endOffsetMs, 10500);
      audio.setSegment(startMs: 5000, endMs: null);
      expect(current()!.endOffsetMs, isNull);
    });

    test('remover limpa a música e a seleção', () async {
      await setUpWith();
      await audio.importFile(await source('a.mp3'));
      audio.remove();
      expect(current(), isNull);
      expect(container.read(selectionProvider), isA<NoSelection>());
      expect(container.read(audioPlanProvider), isNull);
    });
  });
}
