import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/services/app_paths.dart';
import 'package:story_generator/core/services/autosave_service.dart';
import 'package:story_generator/core/services/project_repository.dart';
import 'package:story_generator/features/projects/application/project_providers.dart';

/// Testes de integração: controller + autosave + repositório em disco real.
void main() {
  late Directory root;
  late AppPaths paths;
  late ProviderContainer container;

  ProviderContainer makeContainer({LoadedProject? initial}) =>
      ProviderContainer(
        overrides: [
          appPathsProvider.overrideWithValue(paths),
          initialProjectProvider.overrideWithValue(initial),
        ],
      );

  Future<Map<String, Object?>> readProjectJson(String directory) async =>
      jsonDecode(await File(p.join(directory, 'project.json')).readAsString())
          as Map<String, Object?>;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sg_ctrl_');
    paths = AppPaths(p.join(root.path, 'StoryGenerator'));
    await paths.ensureCreated();
    container = makeContainer();
  });

  tearDown(() async {
    container.dispose();
    await root.delete(recursive: true);
  });

  test('alterações são gravadas automaticamente após o debounce', () async {
    final controller = container.read(projectProvider.notifier);
    final loaded = await controller.createProject('Autosave');

    controller.rename('Renomeado 1');
    controller.rename('Renomeado 2');
    expect(container.read(saveStatusProvider), SaveStatus.pending);
    expect((await readProjectJson(loaded.directory))['name'], 'Autosave');

    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(container.read(saveStatusProvider), SaveStatus.saved);
    expect((await readProjectJson(loaded.directory))['name'], 'Renomeado 2');
  });

  test('flush grava na hora (usado ao fechar a janela)', () async {
    final controller = container.read(projectProvider.notifier);
    final loaded = await controller.createProject('Flush');
    controller.update(
      (p) =>
          p.copyWith(export: const ExportSettings(maxSegmentDurationMs: 30000)),
    );
    await controller.flush();
    final json = await readProjectJson(loaded.directory);
    expect((json['export']! as Map)['maxSegmentDurationMs'], 30000);
  });

  test('projeto é registrado como recente e último aberto', () async {
    final controller = container.read(projectProvider.notifier);
    final loaded = await controller.createProject('Recente');
    final settings = container.read(settingsProvider);
    expect(settings.lastProjectDirectory, loaded.directory);
    expect(settings.recentProjects.first.name, 'Recente');

    await controller.closeProject();
    expect(container.read(projectProvider), isNull);
    expect(container.read(settingsProvider).lastProjectDirectory, isNull);
  });

  test('trocar de projeto grava as alterações pendentes do anterior', () async {
    final controller = container.read(projectProvider.notifier);
    final first = await controller.createProject('Primeiro');
    controller.rename('Primeiro editado');
    await controller.createProject('Segundo'); // sem esperar o debounce

    expect(
      (await readProjectJson(first.directory))['name'],
      'Primeiro editado',
    );
  });

  test('pasta inválida mantém o projeto atual e sai dos recentes', () async {
    final controller = container.read(projectProvider.notifier);
    final current = await controller.createProject('Atual');
    final missing = p.join(root.path, 'nao-existe');
    await container
        .read(settingsProvider.notifier)
        .update(
          (s) => s.withRecent(
            RecentProject(
              id: 'x',
              name: 'Sumiu',
              directory: missing,
              openedAt: DateTime.utc(2026),
            ),
          ),
        );

    await expectLater(
      controller.openProject(missing),
      throwsA(isA<ProjectLoadException>()),
    );
    expect(container.read(projectProvider)?.directory, current.directory);
    expect(
      container
          .read(settingsProvider)
          .recentProjects
          .any((r) => r.directory == missing),
      isFalse,
    );
  });

  test('timeline derivada acompanha as imagens do projeto', () async {
    final controller = container.read(projectProvider.notifier);
    await controller.createProject('Timeline');
    expect(container.read(timelineProvider)!.totalMs, 0);

    controller.update(
      (p) => p.copyWith(
        images: const [
          ImageItem(id: 'a', path: 'a.png', durationMs: 10000),
          ImageItem(
            id: 'b',
            path: 'b.png',
            durationMs: 15000,
            transitionDurationMs: 1000,
          ),
          ImageItem(
            id: 'c',
            path: 'c.png',
            durationMs: 10000,
            transitionDurationMs: 2000,
          ),
        ],
      ),
    );
    expect(container.read(timelineProvider)!.totalMs, 32000);
    await controller.flush();
  });
}
