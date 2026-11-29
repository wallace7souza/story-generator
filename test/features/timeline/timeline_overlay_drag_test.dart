import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/app/theme/sg_theme.dart';
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/services/app_paths.dart';
import 'package:story_generator/core/services/project_repository.dart';
import 'package:story_generator/features/editor/application/selection.dart';
import 'package:story_generator/features/projects/application/project_providers.dart';
import 'package:story_generator/features/timeline/presentation/timeline_panel.dart';

class _NoDiskRepository extends ProjectRepository {
  _NoDiskRepository(AppPaths paths) : super(paths: paths);

  @override
  Future<void> save(String directory, Project project) async {}
}

void main() {
  late ProviderContainer container;

  OverlayItem overlay() =>
      container.read(projectProvider)!.project.overlays.single;

  /// Timeline de 30 s em 1236 px de faixa (1342 − 92 de rótulo − 14):
  /// 1 s = 41,2 px.
  Future<void> pump(WidgetTester tester, {int? endMs = 20000}) async {
    tester.view.physicalSize = const Size(1342, 196);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final paths = AppPaths('C:/tmp/sg');
    final now = DateTime.utc(2026);
    container = ProviderContainer(
      overrides: [
        appPathsProvider.overrideWithValue(paths),
        projectRepositoryProvider.overrideWithValue(_NoDiskRepository(paths)),
        initialProjectProvider.overrideWithValue(
          LoadedProject(
            directory: 'C:/tmp/sg/p',
            project: Project(
              id: 'p',
              name: 'T',
              createdAt: now,
              updatedAt: now,
              images: const [
                ImageItem(id: 'a', path: 'a.png', durationMs: 30000),
              ],
              overlays: [
                OverlayItem(
                  id: 'o',
                  path: 'o.png',
                  width: 100,
                  height: 100,
                  startMs: 10000,
                  endMs: endMs,
                ),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildSgTheme(SgColors.dark()),
          home: const Scaffold(body: TimelinePanel()),
        ),
      ),
    );
  }

  // Centro da barra: 92 (rótulo) + 15 s × 41,2 px; faixa de overlays em y≈?
  Offset barCenter(WidgetTester tester) {
    final finder = find.byTooltip('Overlay');
    return tester.getCenter(finder);
  }

  testWidgets('clique na barra seleciona o overlay', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Overlay'));
    await tester.pump();
    expect(container.read(selectedOverlayIdProvider), 'o');
    await container.read(projectProvider.notifier).flush();
  });

  testWidgets('arrastar a barra move o intervalo mantendo a duração', (
    tester,
  ) async {
    await pump(tester);
    await tester.timedDragFrom(
      barCenter(tester),
      const Offset(82.4, 0), // +2 s
      const Duration(milliseconds: 200),
    );
    await tester.pump();
    expect(overlay().startMs, closeTo(12000, 60));
    expect(overlay().endMs! - overlay().startMs, 10000);
    await container.read(projectProvider.notifier).flush();
  });

  testWidgets('arrastar a borda esquerda ajusta só o início', (tester) async {
    await pump(tester);
    final bar = tester.getRect(find.byTooltip('Overlay'));
    await tester.timedDragFrom(
      Offset(bar.left + 3, bar.center.dy),
      const Offset(-41.2, 0), // −1 s
      const Duration(milliseconds: 200),
    );
    await tester.pump();
    expect(overlay().startMs, closeTo(9000, 60));
    expect(overlay().endMs, 20000);
    await container.read(projectProvider.notifier).flush();
  });
}
