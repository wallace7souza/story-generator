import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/render/split_planner.dart';
import 'package:story_generator/core/timeline/timeline.dart';

Timeline tl(List<(int, int)> images) => Timeline.build([
  for (final (i, (d, t)) in images.indexed)
    ImageItem(
      id: '$i',
      path: '$i.png',
      durationMs: d,
      transition: t > 0 ? TransitionType.fade : TransitionType.none,
      transitionDurationMs: t,
    ),
], fps: 30);

int s(int seconds) => seconds * 30;

void expectInvariants(Timeline t, SplitPlan plan, int maxFrames) {
  expect(plan.segments.first.startFrame, 0);
  expect(plan.segments.last.endFrame, t.totalFrames);
  for (var i = 0; i < plan.segments.length; i++) {
    final seg = plan.segments[i];
    expect(seg.frames, greaterThan(0));
    expect(seg.frames, lessThanOrEqualTo(maxFrames), reason: 'parte $i');
    if (i > 0) expect(seg.startFrame, plan.segments[i - 1].endFrame);
  }
}

void main() {
  test('vídeo dentro do limite gera um único arquivo', () {
    final t = tl([(10000, 0), (15000, 1000), (10000, 2000)]);
    final plan = SplitPlanner.plan(t, maxFrames: s(60));
    expect(plan.segments, [const SegmentRange(0, 960)]);
    expect(plan.cutFrames, isEmpty);
  });

  test('exemplo da especificação com limite de 15 s corta entre imagens', () {
    // Clipes: [0,300) [270,720) com fade 270–300, [660,960) com fade 660–720.
    final t = tl([(10000, 0), (15000, 1000), (10000, 2000)]);
    final plan = SplitPlanner.plan(t, maxFrames: s(15));
    expectInvariants(t, plan, s(15));
    expect(plan.cutFrames.first, 300, reason: 'logo após o fade da 2ª imagem');
    expect(plan.cutKinds.first, CutKind.betweenImages);
    // Nenhum corte dentro de transições.
    for (final cut in plan.cutFrames) {
      expect(cut <= 270 || cut >= 300, isTrue);
      expect(cut <= 660 || cut >= 720, isTrue);
    }
  });

  test('imagem longa obriga corte no meio da imagem, respeitando o limite', () {
    final t = tl([(150000, 0)]); // 150 s
    final plan = SplitPlanner.plan(t, maxFrames: s(60));
    expect(plan.cutFrames, [s(60), s(120)]);
    expect(plan.cutKinds, everyElement(CutKind.midImage));
    expectInvariants(t, plan, s(60));
  });

  test('prefere o corte entre imagens mais tardio dentro do limite', () {
    final t = tl([for (var i = 0; i < 10; i++) (10000, 0)]); // 100 s
    final plan = SplitPlanner.plan(t, maxFrames: s(45));
    expect(plan.cutFrames, [s(40), s(80)]);
    expect(plan.cutKinds, everyElement(CutKind.betweenImages));
  });

  test('evita partes minúsculas: abaixo de 50% do limite corta no meio', () {
    // Troca em 5 s, depois imagem de 100 s; limite 60 s.
    final t = tl([(5000, 0), (100000, 0)]);
    final plan = SplitPlanner.plan(t, maxFrames: s(60));
    expect(plan.cutFrames.first, s(60));
    expect(plan.cutKinds.first, CutKind.midImage);
    expectInvariants(t, plan, s(60));
  });

  test('corte no limite que cairia numa transição recua para antes dela', () {
    // Imagem 1: 50 s; imagem 2: 60 s com fade de 4 s → transição 46–50 s.
    // Sem trocas utilizáveis entre 24 s e 47 s... limite 47 s cai no fade.
    final t = tl([(50000, 0), (60000, 4000)]);
    final plan = SplitPlanner.plan(t, maxFrames: s(47));
    expect(plan.cutFrames.first, s(46));
    expect(plan.cutKinds.first, CutKind.betweenImages);
    expectInvariants(t, plan, s(47));
  });

  test('transição maior que o limite: corte inevitável dentro dela', () {
    final t = tl([(10000, 0), (10000, 8000)]); // fade 2–10 s
    // Força um cenário em que a parte começa no início do fade.
    final plan = SplitPlanner.plan(t, maxFrames: s(5));
    expectInvariants(t, plan, s(5));
    expect(plan.cutKinds, contains(CutKind.insideTransition));
  });

  test('propriedades valem para sequências variadas', () {
    final durations = [3200, 7000, 12000, 4500, 9000, 15000, 2500, 8000];
    final trans = [0, 500, 1000, 0, 2000, 700, 300, 1500];
    final t = tl([for (var i = 0; i < 8; i++) (durations[i], trans[i])]);
    for (final max in [5, 10, 15, 20, 30, 60]) {
      final plan = SplitPlanner.plan(t, maxFrames: s(max));
      expectInvariants(t, plan, s(max));
    }
  });
}
