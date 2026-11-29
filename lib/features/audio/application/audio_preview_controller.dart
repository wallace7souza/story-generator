import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/timeline/timeline.dart';
import '../../preview/application/playback_controller.dart';
import '../../projects/application/project_providers.dart';
import 'audio_controller.dart';

class AudioPreviewState {
  const AudioPreviewState({this.muted = false, this.error});

  final bool muted;

  /// Mensagem se o player do sistema falhou (ex.: codec indisponível).
  final String? error;
}

/// Toca a música no preview, seguindo o relógio de reprodução.
///
/// O vídeo é o mestre: a cada frame calcula-se, pelo [AudioPlan], a posição
/// esperada no arquivo e o volume (com fades). O player só é reposicionado
/// ao iniciar, ao pular na timeline, ao recomeçar uma repetição ou quando
/// a deriva passa de ~150 ms — evitando cortes audíveis.
class AudioPreviewController extends Notifier<AudioPreviewState> {
  AudioPlayer? _player;
  String? _loadedPath;
  bool _playerRunning = false;
  int _lastLoop = -1;
  int _lastFrame = -1;
  double _lastVolume = -1;
  int _framesSinceDriftCheck = 0;

  @override
  AudioPreviewState build() {
    ref.onDispose(() {
      unawaited(_player?.dispose());
      _player = null;
    });
    ref.listen(playbackProvider, (prev, next) => unawaited(_sync(prev, next)));
    // Trocar ou remover a música para o som imediatamente.
    ref.listen(
      projectProvider.select((s) => s?.project.audio?.path),
      (_, _) => unawaited(_stop()),
    );
    return const AudioPreviewState();
  }

  void toggleMute() {
    state = AudioPreviewState(muted: !state.muted, error: state.error);
    if (state.muted) unawaited(_stop());
  }

  Future<void> _sync(PlaybackState? prev, PlaybackState next) async {
    final plan = ref.read(audioPlanProvider);
    final session = ref.read(projectProvider);
    final fps = ref.read(timelineProvider)?.fps ?? 30;
    final audio = session?.project.audio;
    if (!next.playing || state.muted || plan == null || audio == null) {
      await _stop();
      return;
    }

    final t = framesToMs(next.frame, fps);
    final src = plan.sourcePositionAt(t);
    if (src == null) {
      await _stop(); // depois do fim da música: silêncio
      return;
    }

    try {
      final player = await _ensurePlayer(session!.layout.resolve(audio.path));
      final loop = plan.loopIndexAt(t);
      final jumped =
          _lastFrame >= 0 && (next.frame - _lastFrame).abs() > fps ~/ 2;
      _lastFrame = next.frame;

      if (!_playerRunning || jumped || loop != _lastLoop) {
        _lastLoop = loop;
        await player.seek(Duration(milliseconds: src));
        await player.resume();
        _playerRunning = true;
        _framesSinceDriftCheck = 0;
      } else if (++_framesSinceDriftCheck >= fps * 2) {
        _framesSinceDriftCheck = 0;
        final pos = await player.getCurrentPosition();
        if (pos != null && (pos.inMilliseconds - src).abs() > 150) {
          await player.seek(Duration(milliseconds: src));
        }
      }

      // O player do sistema aceita 0–1; volumes acima de 100% só no render.
      final gain = plan.gainAt(t).clamp(0.0, 1.0);
      if ((gain - _lastVolume).abs() > 0.01) {
        _lastVolume = gain;
        await player.setVolume(gain);
      }
    } catch (e) {
      state = AudioPreviewState(
        muted: state.muted,
        error: 'Não foi possível tocar o áudio no preview.',
      );
    }
  }

  Future<AudioPlayer> _ensurePlayer(String path) async {
    var player = _player;
    if (player == null) {
      player = _player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
    }
    if (_loadedPath != path) {
      await player.setSource(DeviceFileSource(path));
      _loadedPath = path;
      _playerRunning = false;
      _lastVolume = -1;
    }
    return player;
  }

  Future<void> _stop() async {
    _lastFrame = -1;
    _lastLoop = -1;
    if (!_playerRunning) return;
    _playerRunning = false;
    try {
      await _player?.pause();
    } catch (_) {}
  }
}

final audioPreviewProvider =
    NotifierProvider<AudioPreviewController, AudioPreviewState>(
      AudioPreviewController.new,
    );
