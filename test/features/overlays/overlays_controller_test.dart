import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_generator/core/composition/composition.dart';
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/services/app_paths.dart';
import 'package:story_generator/core/services/image_probe.dart';
import 'package:story_generator/features/editor/application/selection.dart';
import 'package:story_generator/features/images/application/images_controller.dart';
import 'package:story_generator/features/overlays/application/overlays_controller.dart';
import 'package:story_generator/features/preview/application/playback_controller.dart';
import 'package:story_generator/features/projects/application/project_providers.dart';

class _Probe extends ImageProbe {
  const _Probe();

  @override
  Future<ImageDimensions?> dimensions(String path) async =>
      path.contains('grande')
      ? const ImageDimensions(2000, 1000)
      : const ImageDimensions(200, 100);
}

void main() {
  group('geometria e visibilidade', () {
    const o = OverlayItem(
      id: 'o',
      path: 'o.png',
      width: 200,
      height: 100,
      x: 540,
      y: 400,
      zoom: 1.5,
      startMs: 10000,
      endMs: 20000,
    );

    test('overlayRect é centrado em (x, y) com tamanho × zoom', () {
      expect(Composition.overlayRect(o), const LayerRect(390, 325, 300, 150));
    });

    test('intervalo semiaberto [início, fim) na timeline global', () {
      expect(o.isVisibleAt(9999, 32000), isFalse);
      expect(o.isVisibleAt(10000, 32000), isTrue);
      expect(o.isVisibleAt(19999, 32000), isTrue);
      expect(o.isVisibleAt(20000, 32000), isFalse);
      final untilEnd = o.copyWith(endMs: () => null);
      expect(untilEnd.isVisibleAt(31999, 32000), isTrue);
      expect(untilEnd.effectiveEndMs(32000), 32000);
    });

    test(
      'tamanho inicial: até 40% do canvas, sem ampliar imagens pequenas',
      () {
        const canvas = CanvasSettings();
        expect(
          Composition.initialOverlaySize(
            canvas: canvas,
            sourceWidth: 200,
            sourceHeight: 100,
          ),
          (200.0, 100.0),
        );
        final (w, h) = Composition.initialOverlaySize(
          canvas: canvas,
          sourceWidth: 2000,
          sourceHeight: 1000,
        );
        expect(w, closeTo(432, 1e-9));
        expect(h, closeTo(216, 1e-9));
      },
    );
  });

  group('OverlaysController', () {
    late Directory root;
    late ProviderContainer container;
    late OverlaysController overlays;

    List<OverlayItem> current() =>
        container.read(projectProvider)!.project.overlays;

    Future<String> source(String name) async {
      final f = File(p.join(root.path, 'origem', name));
      await f.create(recursive: true);
      await f.writeAsBytes([1]);
      return f.path;
    }

    setUp(() async {
      root = await Directory.systemTemp.createTemp('sg_overlays_');
      final paths = AppPaths(p.join(root.path, 'StoryGenerator'));
      await paths.ensureCreated();
      container = ProviderContainer(
        overrides: [
          appPathsProvider.overrideWithValue(paths),
          imageProbeProvider.overrideWithValue(const _Probe()),
        ],
      );
      await container.read(projectProvider.notifier).createProject('Overlays');
      container
          .read(projectProvider.notifier)
          .update(
            (p) => p.copyWith(
              images: const [
                ImageItem(id: 'a', path: 'a.png', durationMs: 30000),
              ],
            ),
          );
      overlays = container.read(overlaysControllerProvider);
    });

    tearDown(() async {
      await container.read(projectProvider.notifier).flush();
      container.dispose();
      await root.delete(recursive: true);
    });

    test('importa centralizado, até o fim, e seleciona o último', () async {
      final result = await overlays.importFiles([
        await source('Logo Marca.png'),
        await source('selo grande.webp'),
        await source('anim.gif'),
      ]);
      expect(result.added, hasLength(2));
      expect(result.rejected, ['anim.gif']);
      final logo = current().first;
      expect(logo.path, 'assets/overlays/logo-marca.png');
      expect(logo.name, 'Logo Marca');
      expect((logo.x, logo.y), (540.0, 960.0));
      expect(logo.endMs, isNull);
      expect(current().last.width, closeTo(432, 1e-9));
      expect(container.read(selectedOverlayIdProvider), current().last.id);
    });

    test('setInterval respeita início ≥ 0 e duração mínima', () async {
      await overlays.importFiles([await source('logo.png')]);
      final id = current().single.id;

      overlays.setInterval(id, startMs: -500, endMs: 20000);
      expect((current().single.startMs, current().single.endMs), (0, 20000));

      overlays.setInterval(id, startMs: 15000, endMs: 15020);
      expect(current().single.endMs, 15000 + minOverlayMs);

      overlays.setInterval(id, startMs: 5000, endMs: null);
      expect(current().single.endMs, isNull);
    });

    test('shiftInterval move o intervalo mantendo a duração', () async {
      await overlays.importFiles([await source('logo.png')]);
      final id = current().single.id;
      overlays.setInterval(id, startMs: 10000, endMs: 20000);
      overlays.shiftInterval(id, 3000, totalMs: 30000);
      expect(
        (current().single.startMs, current().single.endMs),
        (13000, 23000),
      );
      overlays.shiftInterval(id, -20000, totalMs: 30000);
      expect((current().single.startMs, current().single.endMs), (0, 10000));
    });

    test(
      'selecionar overlay fora do cursor leva o cursor ao seu início',
      () async {
        await overlays.importFiles([await source('logo.png')]);
        final id = current().single.id;
        overlays.setInterval(id, startMs: 12000, endMs: 15000);
        container.read(playbackProvider.notifier).seek(0);
        container.read(selectionProvider.notifier).selectOverlay(id);
        expect(container.read(playbackProvider).frame, 360);

        // Já visível: o cursor não se move.
        container.read(playbackProvider.notifier).seek(400);
        container.read(selectionProvider.notifier).selectOverlay(id);
        expect(container.read(playbackProvider).frame, 400);
      },
    );

    test('reordenar camadas e remover', () async {
      await overlays.importFiles([
        await source('a.png'),
        await source('b.png'),
        await source('c.png'),
      ]);
      overlays.reorder(2, 0);
      expect(current().map((o) => o.name), ['c', 'a', 'b']);
      overlays.remove(current()[1].id);
      expect(current().map((o) => o.name), ['c', 'b']);
      expect(container.read(selectedOverlayIdProvider), current()[1].id);
    });
  });
}
