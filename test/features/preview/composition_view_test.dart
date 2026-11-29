import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_generator/app/theme/sg_theme.dart';
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/services/app_paths.dart';
import 'package:story_generator/core/services/project_repository.dart';
import 'package:story_generator/features/editor/application/selection.dart';
import 'package:story_generator/features/preview/presentation/composition_view.dart';
import 'package:story_generator/features/projects/application/project_providers.dart';

/// Repositório que não toca o disco: dentro do `testWidgets` o tempo é
/// simulado e E/S real nunca completaria.
class _NoDiskRepository extends ProjectRepository {
  _NoDiskRepository(AppPaths paths) : super(paths: paths);

  @override
  Future<void> save(String directory, Project project) async {}
}

void main() {
  late Directory root;
  late ProviderContainer container;

  ImageItem image() => container.read(projectProvider)!.project.images.single;

  Future<void> pump(WidgetTester tester) async {
    root = Directory.systemTemp.createTempSync('sg_preview_');
    final paths = AppPaths(p.join(root.path, 'StoryGenerator'));
    final now = DateTime.utc(2026);
    container = ProviderContainer(
      overrides: [
        appPathsProvider.overrideWithValue(paths),
        projectRepositoryProvider.overrideWithValue(_NoDiskRepository(paths)),
        initialProjectProvider.overrideWithValue(
          LoadedProject(
            directory: p.join(root.path, 'proj'),
            project: Project(
              id: 'p',
              name: 'Preview',
              createdAt: now,
              updatedAt: now,
              images: const [
                ImageItem(
                  id: 'a',
                  path: 'assets/images/a.png',
                  sourceWidth: 1080,
                  sourceHeight: 1920,
                ),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(() {
      container.dispose();
      root.deleteSync(recursive: true);
    });
    container.read(selectionProvider.notifier).selectImage('a');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildSgTheme(SgColors.dark()),
          home: const Center(
            child: SizedBox(width: 270, height: 480, child: CompositionView()),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('arrastar move a imagem selecionada (em pixels do canvas)', (
    tester,
  ) async {
    await pump(tester);
    // Escala de exibição = 270 / 1080 = 0,25 → 50 px na tela = 200 px no canvas.
    await tester.drag(
      find.byType(CompositionView),
      const Offset(50, -25),
      touchSlopX: 0,
      touchSlopY: 0,
    );
    await tester.pump();
    expect(image().offsetX, closeTo(200, 1));
    expect(image().offsetY, closeTo(-100, 1));
    // Libera o timer do autosave pendente.
    await container.read(projectProvider.notifier).flush();
  });

  testWidgets('roda do mouse altera o zoom', (tester) async {
    await pump(tester);
    final center = tester.getCenter(find.byType(CompositionView));
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(center));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
    await tester.pump();
    expect(image().zoom, greaterThan(1));
    await container.read(projectProvider.notifier).flush();
  });
}
