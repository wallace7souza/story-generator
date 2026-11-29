import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/core/composition/composition.dart';
import 'package:story_generator/core/models/models.dart';

void main() {
  const canvas = CanvasSettings(); // 1080 × 1920

  LayerRect rect(
    double w,
    double h, {
    FitMode mode = FitMode.cover,
    double zoom = 1,
    double dx = 0,
    double dy = 0,
  }) => Composition.imageRect(
    canvas: canvas,
    image: ImageItem(
      id: 'x',
      path: 'x.png',
      fitMode: mode,
      zoom: zoom,
      offsetX: dx,
      offsetY: dy,
    ),
    sourceWidth: w,
    sourceHeight: h,
  );

  void expectAspect(LayerRect r, double w, double h) =>
      expect(r.width / r.height, closeTo(w / h, 1e-9));

  group('cover', () {
    test('paisagem preenche a altura e corta as laterais', () {
      final r = rect(1920, 1080);
      expect(r.height, closeTo(1920, 1e-9));
      expect(r.width, closeTo(3413.333, 1e-3));
      expect(r.centerX, closeTo(540, 1e-9));
      expect(r.centerY, closeTo(960, 1e-9));
      expectAspect(r, 1920, 1080);
    });

    test('imagem 9:16 menor é ampliada até o canvas exato', () {
      final r = rect(540, 960);
      expect(r, const LayerRect(0, 0, 1080, 1920));
    });
  });

  group('contain', () {
    test('paisagem cabe na largura com faixas acima e abaixo', () {
      final r = rect(1920, 1080, mode: FitMode.contain);
      expect(r.width, closeTo(1080, 1e-9));
      expect(r.height, closeTo(607.5, 1e-9));
      expect(r.top, closeTo((1920 - 607.5) / 2, 1e-9));
      expectAspect(r, 1920, 1080);
    });

    test('retrato estreito cabe na altura', () {
      final r = rect(500, 2000, mode: FitMode.contain);
      expect(r.height, closeTo(1920, 1e-9));
      expect(r.width, closeTo(480, 1e-9));
    });
  });

  group('custom', () {
    test('escala 1:1 com os pixels originais, centralizada', () {
      final r = rect(400, 300, mode: FitMode.custom);
      expect(r, const LayerRect(340, 810, 400, 300));
    });
  });

  test('zoom e deslocamento alteram só a composição, sem distorcer', () {
    final r = rect(
      1920,
      1080,
      mode: FitMode.contain,
      zoom: 2,
      dx: 100,
      dy: -50,
    );
    expect(r.width, closeTo(2160, 1e-9));
    expect(r.height, closeTo(1215, 1e-9));
    expect(r.centerX, closeTo(640, 1e-9));
    expect(r.centerY, closeTo(910, 1e-9));
    expectAspect(r, 1920, 1080);
  });

  test('toEvenPixels arredonda para dimensões pares mantendo o centro', () {
    const r = LayerRect(10.4, 20.6, 101.3, 57.2);
    final even = r.toEvenPixels();
    expect(even.width % 2, 0);
    expect(even.height % 2, 0);
    expect(even.centerX, closeTo(r.centerX, 1));
    expect(even.centerY, closeTo(r.centerY, 1));
  });
}
