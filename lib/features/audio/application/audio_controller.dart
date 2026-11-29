import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/audio/audio_plan.dart';
import '../../../core/models/models.dart';
import '../../../core/services/asset_importer.dart';
import '../../../core/services/ffmpeg/ffmpeg_locator.dart';
import '../../../core/services/ffmpeg/media_info_service.dart';
import '../../editor/application/selection.dart';
import '../../projects/application/project_providers.dart';

// ---------------------------------------------------------------------------
// FFmpeg / mídia
// ---------------------------------------------------------------------------

final ffmpegLocatorProvider = Provider<FfmpegLocator>((ref) => FfmpegLocator());

final mediaInfoProvider = Provider<MediaInfoService>(
  (ref) => MediaInfoService(ref.watch(ffmpegLocatorProvider)),
);

/// Onde o FFmpeg foi encontrado (nulo = não encontrado).
final ffmpegToolsProvider = FutureProvider<FfmpegTools?>(
  (ref) => ref.watch(ffmpegLocatorProvider).locate(),
);

/// Duração via player do sistema, usada se o FFprobe não estiver disponível.
typedef DurationFallback = Future<int?> Function(String path);

final audioDurationFallbackProvider = Provider<DurationFallback>(
  (ref) => (path) async {
    final player = AudioPlayer();
    try {
      await player.setSource(DeviceFileSource(path));
      final d = await player.getDuration();
      return d?.inMilliseconds;
    } catch (_) {
      return null;
    } finally {
      await player.dispose();
    }
  },
);

/// Forma de onda do arquivo (caminho absoluto), calculada uma vez.
final waveformProvider = FutureProvider.family<Waveform?, String>(
  (ref, path) => ref.read(mediaInfoProvider).waveform(path),
);

/// Plano da música na timeline atual (nulo sem música ou sem imagens).
final audioPlanProvider = Provider<AudioPlan?>((ref) {
  final audio = ref.watch(projectProvider.select((s) => s?.project.audio));
  final total = ref.watch(timelineProvider.select((t) => t?.totalMs ?? 0));
  if (audio == null || audio.sourceDurationMs == null) return null;
  return AudioPlan.from(
    audio,
    sourceDurationMs: audio.sourceDurationMs!,
    projectTotalMs: total,
  );
});

// ---------------------------------------------------------------------------
// Operações
// ---------------------------------------------------------------------------

class AudioImportException implements Exception {
  const AudioImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AudioController {
  AudioController(this.ref);

  final Ref ref;
  static const _uuid = Uuid();

  ProjectController get _project => ref.read(projectProvider.notifier);

  /// Copia o arquivo para o projeto e o define como música (substitui a
  /// anterior; a cópia antiga é removida na próxima abertura do projeto).
  Future<AudioTrack> importFile(String path) async {
    final session = ref.read(projectProvider);
    if (session == null) {
      throw const AudioImportException('Nenhum projeto aberto.');
    }
    if (!AssetKind.audio.accepts(path)) {
      throw AudioImportException(
        'Formato não suportado: ${p.basename(path)}. Use MP3, WAV, AAC ou M4A.',
      );
    }
    final info = await ref.read(mediaInfoProvider).audioInfo(path);
    final durationMs =
        info?.durationMs ?? await ref.read(audioDurationFallbackProvider)(path);
    if (durationMs == null || durationMs <= 0) {
      throw AudioImportException(
        'Não foi possível ler o áudio de ${p.basename(path)}.',
      );
    }
    final relative = await ref
        .read(assetImporterProvider)
        .import(session.layout, path, AssetKind.audio);
    final previous = session.project.audio;
    final track = AudioTrack(
      id: _uuid.v4(),
      path: relative,
      name: p.basenameWithoutExtension(path),
      sourceDurationMs: durationMs,
      // Ao trocar de música, mantém as preferências de mixagem.
      volume: previous?.volume ?? 1.0,
      fadeInMs: previous?.fadeInMs ?? 0,
      fadeOutMs: previous?.fadeOutMs ?? 1500,
      loop: previous?.loop ?? true,
      trimToProject: previous?.trimToProject ?? true,
    );
    _project.update((project) => project.copyWith(audio: () => track));
    ref.read(selectionProvider.notifier).selectAudio();
    return track;
  }

  void remove() {
    _project.update((project) => project.copyWith(audio: () => null));
    if (ref.read(selectionProvider) is AudioSelection) {
      ref.read(selectionProvider.notifier).clear();
    }
  }

  void update(AudioTrack Function(AudioTrack) change) {
    _project.update((project) {
      final audio = project.audio;
      if (audio == null) return project;
      final next = change(audio);
      return identical(next, audio)
          ? project
          : project.copyWith(audio: () => next);
    });
  }

  /// Define o trecho do arquivo, garantindo pelo menos 0,5 s.
  void setSegment({required int startMs, required int? endMs}) {
    update((a) {
      final duration = a.sourceDurationMs ?? 1 << 31;
      final start = startMs.clamp(0, duration - 500).toInt();
      final end = endMs?.clamp(start + 500, duration).toInt();
      return a.copyWith(startOffsetMs: start, endOffsetMs: () => end);
    });
  }
}

final audioControllerProvider = Provider<AudioController>(AudioController.new);
