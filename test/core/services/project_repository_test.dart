import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/services/app_paths.dart';
import 'package:story_generator/core/services/asset_importer.dart';
import 'package:story_generator/core/services/project_repository.dart';
import 'package:story_generator/core/services/settings_service.dart';

void main() {
  late Directory root;
  late AppPaths paths;
  late ProjectRepository repo;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sg_repo_');
    paths = AppPaths(p.join(root.path, 'StoryGenerator'));
    await paths.ensureCreated();
    repo = ProjectRepository(paths: paths);
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  test('cria projeto com estrutura de pastas e project.json', () async {
    final loaded = await repo.create('Promoção de Verão');
    final dir = loaded.directory;

    expect(p.isWithin(paths.projectsDir, dir), isTrue);
    expect(p.basename(dir), startsWith('promocao-de-verao-'));
    for (final sub in [
      'assets/images',
      'assets/overlays',
      'assets/audio',
      'output',
    ]) {
      expect(await Directory(p.join(dir, sub)).exists(), isTrue, reason: sub);
    }
    expect(await File(p.join(dir, 'project.json')).exists(), isTrue);
    expect(loaded.project.id, hasLength(36));
  });

  test('reabre o projeto salvo com as alterações', () async {
    final loaded = await repo.create('Teste');
    final changed = loaded.project.copyWith(
      name: 'Renomeado',
      images: const [ImageItem(id: 'i', path: 'assets/images/a.png')],
    );
    await repo.save(loaded.directory, changed);

    final reopened = await repo.open(loaded.directory);
    expect(reopened.project.name, 'Renomeado');
    expect(reopened.project.images.single.path, 'assets/images/a.png');
    expect(reopened.recoveredFromBackup, isFalse);
  });

  test('recupera do backup quando project.json está corrompido', () async {
    final loaded = await repo.create('Teste');
    await repo.save(loaded.directory, loaded.project.copyWith(name: 'v2'));
    await repo.save(loaded.directory, loaded.project.copyWith(name: 'v3'));
    await File(loaded.layout.projectFile).writeAsString('{"id": "corr');

    final reopened = await repo.open(loaded.directory);
    expect(reopened.project.name, 'v2');
    expect(reopened.recoveredFromBackup, isTrue);
  });

  test('pasta sem projeto gera ProjectLoadException', () async {
    final empty = await Directory(p.join(root.path, 'vazia')).create();
    expect(() => repo.open(empty.path), throwsA(isA<ProjectLoadException>()));
  });

  test('lista projetos do mais recente para o mais antigo', () async {
    var t = DateTime.utc(2026, 1, 1);
    final clockRepo = ProjectRepository(
      paths: paths,
      clock: () => t = t.add(const Duration(hours: 1)),
    );
    await clockRepo.create('Antigo');
    await clockRepo.create('Novo');
    await Directory(p.join(paths.projectsDir, 'lixo')).create();

    final list = await repo.list();
    expect(list.map((s) => s.name), ['Novo', 'Antigo']);
  });

  test('salvar cópia duplica assets, troca id e ignora output', () async {
    final loaded = await repo.create('Original');
    final source = File(p.join(root.path, 'Foto Ação.PNG'));
    await source.writeAsBytes([1, 2, 3]);
    final rel = await const AssetImporter().import(
      loaded.layout,
      source.path,
      AssetKind.image,
    );
    await File(p.join(loaded.layout.outputDir, 'video.mp4')).writeAsBytes([9]);
    final withImage = loaded.project.copyWith(
      images: [ImageItem(id: 'i', path: rel)],
    );
    await repo.save(loaded.directory, withImage);

    final copy = await repo.saveCopy(
      LoadedProject(project: withImage, directory: loaded.directory),
      'Cópia',
    );

    expect(copy.directory, isNot(loaded.directory));
    expect(copy.project.id, isNot(withImage.id));
    expect(copy.project.name, 'Cópia');
    expect(await File(copy.layout.resolve(rel)).readAsBytes(), [1, 2, 3]);
    expect(
      await File(p.join(copy.layout.outputDir, 'video.mp4')).exists(),
      isFalse,
    );
    final reopened = await repo.open(copy.directory);
    expect(reopened.project.images.single.path, rel);
  });

  test('ao abrir, remove cópias de assets não referenciadas', () async {
    final loaded = await repo.create('Limpeza');
    final keep = File(loaded.layout.resolve('assets/images/fica.png'));
    final orphan = File(loaded.layout.resolve('assets/images/sobra.png'));
    final orphanAudio = File(loaded.layout.resolve('assets/audio/velha.mp3'));
    for (final f in [keep, orphan, orphanAudio]) {
      await f.writeAsBytes([1]);
    }
    await repo.save(
      loaded.directory,
      loaded.project.copyWith(
        images: const [ImageItem(id: 'i', path: 'assets/images/fica.png')],
      ),
    );

    await repo.open(loaded.directory);
    expect(await keep.exists(), isTrue);
    expect(await orphan.exists(), isFalse);
    expect(await orphanAudio.exists(), isFalse);
  });

  group('AssetImporter', () {
    test('copia com nome seguro, caminho relativo e sem colisão', () async {
      final loaded = await repo.create('Assets');
      final source = File(p.join(root.path, 'Minha Foto.JPG'));
      await source.writeAsBytes([7]);

      const importer = AssetImporter();
      final a = await importer.import(
        loaded.layout,
        source.path,
        AssetKind.image,
      );
      final b = await importer.import(
        loaded.layout,
        source.path,
        AssetKind.image,
      );

      expect(a, 'assets/images/minha-foto.jpg');
      expect(b, 'assets/images/minha-foto-2.jpg');
      expect(await source.readAsBytes(), [7], reason: 'original intacto');
    });

    test('rejeita formatos não suportados', () async {
      final loaded = await repo.create('Assets');
      final source = File(p.join(root.path, 'doc.gif'));
      await source.writeAsBytes([1]);
      expect(
        () => const AssetImporter().import(
          loaded.layout,
          source.path,
          AssetKind.image,
        ),
        throwsA(isA<UnsupportedAssetException>()),
      );
      expect(AssetKind.audio.accepts('x.M4A'), isTrue);
      expect(AssetKind.overlay.accepts('x.webp'), isTrue);
    });
  });

  group('SettingsService', () {
    test('padrões quando não existe arquivo; ida e volta', () async {
      final service = SettingsService(paths: paths);
      expect((await service.load()).theme, AppThemePreference.dark);

      await service.save(
        const AppSettings(
          lastProjectDirectory: 'C:/x',
          defaultMaxSegmentMs: 30000,
        ),
      );
      final loaded = await service.load();
      expect(loaded.lastProjectDirectory, 'C:/x');
      expect(loaded.defaultMaxSegmentMs, 30000);
    });

    test('arquivo irrecuperável volta aos padrões', () async {
      await File(paths.settingsFile).writeAsString('???');
      final loaded = await SettingsService(paths: paths).load();
      expect(loaded.recentProjects, isEmpty);
    });
  });
}
