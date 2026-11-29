import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../projects/application/project_providers.dart';

/// Posição do cursor de reprodução (em frames da timeline global).
class PlaybackState {
  const PlaybackState({this.frame = 0, this.playing = false});

  final int frame;
  final bool playing;

  PlaybackState copyWith({int? frame, bool? playing}) => PlaybackState(
    frame: frame ?? this.frame,
    playing: playing ?? this.playing,
  );
}

/// Relógio de reprodução do preview.
///
/// Usa um [Stopwatch] como referência para não acumular atraso: o frame
/// exibido é sempre `início + tempo decorrido × fps`, mesmo que algum tick
/// do timer atrase.
class PlaybackController extends Notifier<PlaybackState> {
  Timer? _ticker;
  final Stopwatch _clock = Stopwatch();
  int _startFrame = 0;

  int get _total => ref.read(timelineProvider)?.totalFrames ?? 0;
  int get _fps => ref.read(timelineProvider)?.fps ?? 30;

  @override
  PlaybackState build() {
    ref.onDispose(_stopTicker);
    // Trocar de projeto volta ao início.
    ref.watch(projectProvider.select((s) => s?.project.id));
    // Se a timeline encolher, mantém o cursor dentro dela.
    ref.listen(timelineProvider.select((t) => t?.totalFrames ?? 0), (_, total) {
      if (state.frame >= total && total > 0) {
        seek(total - 1);
      } else if (total == 0) {
        pause();
        state = const PlaybackState();
      }
    });
    _stopTicker();
    return const PlaybackState();
  }

  void play() {
    final total = _total;
    if (total == 0 || state.playing) return;
    final from = state.frame >= total - 1 ? 0 : state.frame;
    _startFrame = from;
    _clock
      ..reset()
      ..start();
    _ticker = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
    state = PlaybackState(frame: from, playing: true);
  }

  void pause() {
    if (!state.playing) return;
    _stopTicker();
    state = state.copyWith(playing: false);
  }

  void toggle() => state.playing ? pause() : play();

  /// Move o cursor; durante a reprodução, continua tocando a partir dali.
  void seek(int frame) {
    final total = _total;
    final clamped = total == 0 ? 0 : frame.clamp(0, total - 1);
    if (state.playing) {
      _startFrame = clamped;
      _clock
        ..reset()
        ..start();
    }
    state = state.copyWith(frame: clamped);
  }

  void _tick() {
    final total = _total;
    final elapsedFrames = (_clock.elapsedMicroseconds * _fps / 1e6).floor();
    final frame = _startFrame + elapsedFrames;
    if (frame >= total - 1) {
      _stopTicker();
      state = PlaybackState(frame: total == 0 ? 0 : total - 1);
      return;
    }
    if (frame != state.frame) state = state.copyWith(frame: frame);
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
    _clock.stop();
  }
}

final playbackProvider = NotifierProvider<PlaybackController, PlaybackState>(
  PlaybackController.new,
);
