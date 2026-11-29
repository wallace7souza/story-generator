import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/timeline/timeline.dart';

ImageItem img(
  String id,
  int durationMs, {
  int transitionMs = 0,
  TransitionType transition = TransitionType.fade,
}) => ImageItem(
  id: id,
  path: 'assets/images/$id.png',
  durationMs: durationMs,
  transition: transition,
  transitionDurationMs: transitionMs,
);

void main() {
  group('conversão ms ↔ frames', () {
    test('arredonda ao frame mais próximo a 30 fps', () {
      expect(msToFrames(1000, 30), 30);
      expect(msToFrames(33, 30), 1);
      expect(msToFrames(16, 30), 0);
      expect(msToFrames(17, 30), 1);
      expect(framesToMs(30, 30), 1000);
      expect(framesToMs(1, 30), 33);
    });
  });

  group('Timeline.build', () {
    test('timeline vazia', () {
      final t = Timeline.build(const [], fps: 30);
      expect(t.totalFrames, 0);
      expect(t.totalMs, 0);
      expect(t.isEmpty, isTrue);
      expect(t.stateAt(0), isNull);
    });

    test('exemplo da especificação: 10+15+10 − 1 − 2 = 32 s', () {
      final t = Timeline.build([
        img('a', 10000, transitionMs: 5000), // ignorada: primeira imagem
        img('b', 15000, transitionMs: 1000),
        img('c', 10000, transitionMs: 2000),
      ], fps: 30);

      expect(t.totalFrames, 960);
      expect(t.totalMs, 32000);
      expect(t.clips.map((c) => c.startFrame), [0, 270, 660]);
      expect(t.clips.map((c) => c.endFrame), [300, 720, 960]);
    });

    test('primeira imagem nunca tem transição de entrada', () {
      final t = Timeline.build([img('a', 3000, transitionMs: 1000)], fps: 30);
      final first = t.clips.single;
      expect(first.transitionFrames, 0);
      expect(first.transition, TransitionType.none);
      expect(t.totalMs, 3000);
    });

    test('transição "none" não sobrepõe imagens, mesmo com duração', () {
      final t = Timeline.build([
        img('a', 2000),
        img('b', 2000, transitionMs: 1000, transition: TransitionType.none),
      ], fps: 30);
      expect(t.totalMs, 4000);
      expect(t.clips[1].startFrame, 60);
      expect(t.clips[1].hasTransition, isFalse);
    });

    test('transição é limitada à duração da própria imagem', () {
      final t = Timeline.build([
        img('a', 5000),
        img('b', 1000, transitionMs: 3000),
      ], fps: 30);
      expect(t.clips[1].transitionFrames, 30);
      expect(t.clips[1].transitionWasClamped, isTrue);
      expect(t.totalMs, 5000);
    });

    test('transição é limitada ao que sobra da imagem anterior', () {
      // b tem 2 s e entra com 1,5 s de transição: sobram 0,5 s livres.
      // c pede 1 s de transição, mas só cabe 0,5 s.
      final t = Timeline.build([
        img('a', 4000),
        img('b', 2000, transitionMs: 1500),
        img('c', 3000, transitionMs: 1000),
      ], fps: 30);
      expect(t.clips[1].transitionFrames, 45);
      expect(t.clips[2].transitionFrames, 15);
      expect(t.clips[2].transitionWasClamped, isTrue);
      // Nunca três imagens ao mesmo tempo: c começa depois que a termina.
      expect(t.clips[2].startFrame, greaterThanOrEqualTo(t.clips[0].endFrame));
      expect(t.totalFrames, 120 + 60 - 45 + 90 - 15);
    });

    test('a fórmula T = Σd − Σt vale para durações não múltiplas de frame', () {
      final images = [
        img('a', 1234),
        img('b', 2345, transitionMs: 333),
        img('c', 3456, transitionMs: 777),
      ];
      final t = Timeline.build(images, fps: 30);
      final sumD = t.clips.fold<int>(0, (s, c) => s + c.durationFrames);
      final sumT = t.clips.fold<int>(0, (s, c) => s + c.transitionFrames);
      expect(t.totalFrames, sumD - sumT);
    });

    test('clipById encontra o clipe da imagem', () {
      final t = Timeline.build([img('a', 1000), img('b', 1000)], fps: 30);
      expect(t.clipById('b')?.index, 1);
      expect(t.clipById('x'), isNull);
    });
  });

  group('Timeline.stateAt', () {
    final t = Timeline.build([
      img('a', 10000),
      img('b', 15000, transitionMs: 1000),
      img('c', 10000, transitionMs: 2000),
    ], fps: 30);

    test('fora de transições mostra uma única imagem', () {
      final s = t.stateAt(100)!;
      expect(s.clipIndex, 0);
      expect(s.inTransition, isFalse);
      expect(s.transitionProgress, 1);
    });

    test('durante a transição informa a imagem que sai e o progresso', () {
      final s = t.stateAt(285)!; // b começa em 270, transição de 30 frames
      expect(s.clipIndex, 1);
      expect(s.previousClipIndex, 0);
      expect(s.transitionProgress, closeTo(0.5, 1e-9));
    });

    test('no fim da transição a imagem seguinte já está sozinha', () {
      final s = t.stateAt(300)!;
      expect(s.clipIndex, 1);
      expect(s.inTransition, isFalse);
    });

    test('frames fora do intervalo são limitados', () {
      expect(t.stateAt(-10)!.clipIndex, 0);
      expect(t.stateAt(99999)!.clipIndex, 2);
    });
  });
}
