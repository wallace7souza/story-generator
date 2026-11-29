import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/core/audio/audio_plan.dart';
import 'package:story_generator/core/models/audio_track.dart';

AudioPlan plan({
  int source = 20000,
  int total = 32000,
  int start = 0,
  int? end,
  int fadeIn = 0,
  int fadeOut = 0,
  bool loop = true,
  bool trim = true,
  double volume = 1,
}) => AudioPlan.from(
  AudioTrack(
    id: 'a',
    path: 'a.mp3',
    startOffsetMs: start,
    endOffsetMs: end,
    fadeInMs: fadeIn,
    fadeOutMs: fadeOut,
    loop: loop,
    trimToProject: trim,
    volume: volume,
  ),
  sourceDurationMs: source,
  projectTotalMs: total,
);

void main() {
  group('repetição e corte', () {
    test('música de 20 s em vídeo de 32 s: repete e termina com o vídeo', () {
      final p = plan();
      expect(p.audioEndMs, 32000);
      expect(p.repetitions, 2);
      expect(p.sourcePositionAt(0), 0);
      expect(p.sourcePositionAt(19999), 19999);
      expect(p.sourcePositionAt(20000), 0);
      expect(p.sourcePositionAt(25000), 5000);
      expect(p.sourcePositionAt(32000), isNull);
      expect(p.loopIndexAt(25000), 1);
    });

    test('sem repetição: toca uma vez e o resto é silêncio', () {
      final p = plan(loop: false);
      expect(p.audioEndMs, 20000);
      expect(p.trailingSilenceMs, 12000);
      expect(p.sourcePositionAt(21000), isNull);
      expect(p.gainAt(21000), 0);
    });

    test('música mais longa que o vídeo é cortada no fim do vídeo', () {
      final p = plan(source: 180000, loop: false);
      expect(p.audioEndMs, 32000);
      expect(p.repetitions, 1);
    });

    test('trecho [início, fim) do arquivo', () {
      final p = plan(source: 60000, start: 10000, end: 18000);
      expect(p.segmentLengthMs, 8000);
      expect(p.sourcePositionAt(0), 10000);
      expect(p.sourcePositionAt(8000), 10000);
      expect(p.sourcePositionAt(9000), 11000);
      expect(p.repetitions, 4);
    });

    test('fim além do arquivo e início inválido são limitados', () {
      final p = plan(source: 10000, start: 50000, end: 99999);
      expect(p.segmentEndMs, 10000);
      expect(p.segmentStartMs, 9900);
    });

    test('"terminar com o vídeo" desligado: só repetições completas', () {
      final p = plan(trim: false, fadeOut: 2000);
      expect(p.audioEndMs, 20000);
      expect(p.fadeOutEndMs, 20000);
      expect(p.sourcePositionAt(25000), isNull);
    });

    test('desligado com música mais longa: corte seco antes do fade', () {
      final p = plan(source: 180000, loop: false, trim: false, fadeOut: 2000);
      expect(p.audioEndMs, 32000);
      expect(p.cutBeforeFadeEnds, isTrue);
      expect(p.gainAt(31000), 1);
    });
  });

  group('volume e fades', () {
    test('fade-in do início e fade-out terminando no fim do vídeo', () {
      final p = plan(fadeIn: 1000, fadeOut: 2000, volume: 0.8);
      expect(p.gainAt(0), 0);
      expect(p.gainAt(500), closeTo(0.4, 1e-9));
      expect(p.gainAt(1000), closeTo(0.8, 1e-9));
      expect(p.gainAt(15000), closeTo(0.8, 1e-9));
      expect(p.gainAt(31000), closeTo(0.4, 1e-9));
      expect(p.gainAt(31999), closeTo(0.0004, 1e-6));
    });

    test('fades maiores que o áudio são reduzidos proporcionalmente', () {
      final p = plan(total: 4000, fadeIn: 3000, fadeOut: 3000);
      expect(p.fadeInMs + p.fadeOutMs, lessThanOrEqualTo(4000));
      expect(p.fadeInMs, p.fadeOutMs);
    });
  });

  group('filtro FFmpeg', () {
    test('com repetição, fades, volume e preenchimento até o fim', () {
      final f = plan(
        fadeIn: 1000,
        fadeOut: 2000,
        volume: 0.8,
      ).ffmpegFilter(inputIndex: 4, outLabel: 'aout');
      expect(
        f,
        '[4:a]aformat=sample_rates=48000:channel_layouts=stereo,'
        'atrim=start=0.000:end=20.000,asetpts=PTS-STARTPTS,'
        'aloop=loop=-1:size=2147483647,'
        'atrim=duration=32.000,asetpts=PTS-STARTPTS,'
        'afade=t=in:st=0:d=1.000,afade=t=out:st=30.000:d=2.000,'
        'volume=0.800,apad=whole_dur=32.000[aout]',
      );
    });

    test('sem repetição não usa aloop e completa com silêncio', () {
      final f = plan(loop: false).ffmpegFilter(inputIndex: 0, outLabel: 'a');
      expect(f, isNot(contains('aloop')));
      expect(f, contains('atrim=duration=20.000'));
      expect(f, endsWith('apad=whole_dur=32.000[a]'));
    });
  });
}
