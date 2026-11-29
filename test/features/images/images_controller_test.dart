import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/services/app_paths.dart';
import 'package:story_generator/core/services/image_probe.dart';
import 'package:story_generator/features/editor/application/selection.dart';
import 'package:story_generator/features/images/application/images_controller.dart';
import 'package:story_generator/features/preview/application/playback_controller.dart';
import 'package:story_generator/features/projects/application/project_providers.dart';

/// Sonda falsa: o engine de imagens não está disponível em testes puros.
class FakeProbe extends ImageProbe {
  const FakeProbe();

  @override
  Future<ImageDimensions?> dimensions(String path) async =>
      path.contains('corrompida') ? null : const ImageDimensions(1200, 1600);
}

void main() {
  late Directory root;
  late ProviderContainer container;
  late ImagesController images;

  List<ImageItem> current() => container.read(projectProvider)!.project.images;

  Future<String> source(String name) async {
    final file = File(p.join(root.path, 'origem', name));
    await file.create(recursive: true);
    await file.writeAsBytes([1, 2, 3]);
    return file.path;
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sg_images_');
    final paths = AppPaths(p.join(root.path, 'StoryGenerator'));
    await paths.ensureCreated();
    container = ProviderContainer(
      overrides: [
        appPathsProvider.overrideWithValue(paths),
        imageProbeProvider.overrideWithValue(const FakeProbe()),
      ],
    );
    await container.read(projectProvider.notifier).createProject('Imagens');
    images = container.read(imagesControllerProvider);
  });

  tearDown(() async {
    await container.read(projectProvider.notifier).flush();
    container.dispose();
    await root.delete(recursive: true);
  });

  test('importa cópias com dimensões e ignora formatos inválidos', () async {
    final result = await images.importFiles([
      await source('a.jpg'),
      await source('b.PNG'),
      await source('c.gif'),
      await source('corrompida.webp'),
    ]);

    expect(result.added, hasLength(2));
    expect(result.rejected, ['c.gif', 'corrompida.webp']);
    expect(current().map((i) => i.path), [
      'assets/images/a.jpg',
      'assets/images/b.png',
    ]);
    expect(current().first.sourceWidth, 1200);
    final layout = container.read(projectProvider)!.layout;
    expect(await File(layout.resolve('assets/images/a.jpg')).exists(), isTrue);
    // A primeira importada fica selecionada.
    expect(container.read(selectedImageIdProvider), current().first.id);
  });

  test('importação entra logo após a imagem selecionada', () async {
    await images.importFiles([await source('a.jpg'), await source('b.jpg')]);
    container.read(selectionProvider.notifier).selectImage(current()[0].id);
    await images.importFiles([await source('meio.jpg')]);
    expect(current().map((i) => p.basename(i.path)), [
      'a.jpg',
      'meio.jpg',
      'b.jpg',
    ]);
  });

  test('reordena e remove selecionando a vizinha', () async {
    await images.importFiles([
      await source('a.jpg'),
      await source('b.jpg'),
      await source('c.jpg'),
    ]);
    images.reorder(0, 2);
    expect(current().map((i) => p.basename(i.path)), [
      'b.jpg',
      'c.jpg',
      'a.jpg',
    ]);

    final c = current()[1];
    images.remove(c.id);
    expect(current().map((i) => p.basename(i.path)), ['b.jpg', 'a.jpg']);
    expect(container.read(selectedImageIdProvider), current()[1].id);

    images.remove(current()[0].id);
    images.remove(current()[0].id);
    expect(current(), isEmpty);
    expect(container.read(selectionProvider), isA<NoSelection>());
  });

  test('updateImage e aplicar a todas', () async {
    await images.importFiles([await source('a.jpg'), await source('b.jpg')]);
    final id = current()[1].id;
    images.updateImage(
      id,
      (i) => i.copyWith(durationMs: 8000, fitMode: FitMode.contain, zoom: 1.5),
    );
    expect(current()[1].durationMs, 8000);
    expect(current()[1].fitMode, FitMode.contain);
    expect(current()[0].durationMs, ImageItem.defaultDurationMs);

    images.applyDurationToAll(3000);
    images.applyTransitionToAll(TransitionType.slideUp, 700);
    expect(current().every((i) => i.durationMs == 3000), isTrue);
    expect(
      current().every((i) => i.transition == TransitionType.slideUp),
      isTrue,
    );
    expect(container.read(timelineProvider)!.totalMs, 3000 + 3000 - 700);
  });

  test('selecionar uma imagem leva o cursor ao fim da sua transição', () async {
    await images.importFiles([await source('a.jpg'), await source('b.jpg')]);
    // a: 0–150 frames; b entra em 135 com fade de 15 frames → visível em 150.
    container.read(selectionProvider.notifier).selectImage(current()[1].id);
    expect(container.read(playbackProvider).frame, 150);
  });

  test('reprodução para ao chegar no último frame', () {
    fakeAsync((async) {
      final c = ProviderContainer(
        overrides: [
          appPathsProvider.overrideWithValue(AppPaths(root.path)),
          initialProjectProvider.overrideWithValue(
            container.read(projectProvider)!,
          ),
        ],
      );
      c
          .read(projectProvider.notifier)
          .update(
            (p) => p.copyWith(
              images: const [
                ImageItem(id: 'x', path: 'x.png', durationMs: 1000),
              ],
            ),
          );
      final playback = c.read(playbackProvider.notifier);
      playback.play();
      expect(c.read(playbackProvider).playing, isTrue);
      // O relógio real (Stopwatch) não avança no fakeAsync; o teste garante
      // apenas os estados e a parada pelo seek.
      playback.seek(29);
      async.elapse(const Duration(milliseconds: 50));
      expect(c.read(playbackProvider).playing, isFalse);
      expect(c.read(playbackProvider).frame, 29);
      c.dispose();
    });
  });
}
