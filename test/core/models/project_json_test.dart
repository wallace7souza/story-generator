import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/core/models/models.dart';

Project sampleProject() {
  final t = DateTime.utc(2026, 11, 29, 12);
  return Project(
    id: 'p-1',
    name: 'Promoção de Verão',
    createdAt: t,
    updatedAt: t,
    export: const ExportSettings(maxSegmentDurationMs: 45000),
    images: const [
      ImageItem(id: 'i-2', path: 'assets/images/b.png', order: 7),
      ImageItem(
        id: 'i-1',
        path: 'assets/images/a.jpg',
        durationMs: 8000,
        transition: TransitionType.slideUp,
        transitionDurationMs: 750,
        fitMode: FitMode.custom,
        zoom: 1.5,
        offsetX: -20,
        offsetY: 40.5,
      ),
    ],
    overlays: const [
      OverlayItem(
        id: 'o-1',
        path: 'assets/overlays/logo.png',
        name: 'Logo',
        width: 200,
        height: 100,
        opacity: 0.8,
        startMs: 10000,
        endMs: 20000,
      ),
    ],
    audio: const AudioTrack(
      id: 'a-1',
      path: 'assets/audio/musica.mp3',
      volume: 0.7,
      startOffsetMs: 3000,
      fadeInMs: 1000,
      fadeOutMs: 2000,
    ),
  );
}

void main() {
  test('ida e volta pelo JSON preserva todos os campos', () {
    final original = sampleProject();
    final text = jsonEncode(original.toJson());
    final decoded = jsonDecode(text) as Map<String, Object?>;
    final restored = Project.fromJson(ProjectMigrator.migrate(decoded));

    expect(decoded['schemaVersion'], Project.schemaVersion);
    expect(jsonEncode(restored.toJson()), text);
    expect(restored.name, 'Promoção de Verão');
    expect(restored.export.maxSegmentDurationMs, 45000);
    expect(restored.images[1].transition, TransitionType.slideUp);
    expect(restored.images[1].fitMode, FitMode.custom);
    expect(restored.overlays.single.endMs, 20000);
    expect(restored.audio!.volume, 0.7);
  });

  test('a ordem da lista é normalizada no campo order', () {
    final json = sampleProject().toJson();
    final images = (json['images']! as List).cast<Map<String, Object?>>();
    expect(images.map((i) => i['order']), [0, 1]);
    expect(images.map((i) => i['id']), ['i-2', 'i-1']);
  });

  test('ao carregar, as imagens são ordenadas pelo campo order', () {
    final project = Project.fromJson({
      'schemaVersion': 1,
      'id': 'x',
      'images': [
        {'id': 'b', 'path': 'b.png', 'order': 1},
        {'id': 'a', 'path': 'a.png', 'order': 0},
      ],
    });
    expect(project.images.map((i) => i.id), ['a', 'b']);
  });

  test('campos ausentes ou inválidos recebem padrões', () {
    final project = Project.fromJson({
      'id': 'x',
      'canvas': 'lixo',
      'images': [
        {'id': 'a', 'path': 'a.png', 'durationMs': -5, 'transition': '???'},
      ],
      'audio': null,
    });
    expect(project.name, 'Sem título');
    expect(project.canvas, const CanvasSettings());
    expect(project.images.single.durationMs, ImageItem.minDurationMs);
    expect(project.images.single.transition, TransitionType.none);
    expect(project.audio, isNull);
  });

  group('ProjectMigrator', () {
    test('arquivo sem schemaVersion é migrado para a versão atual', () {
      final migrated = ProjectMigrator.migrate({'id': 'x'});
      expect(migrated['schemaVersion'], Project.schemaVersion);
    });

    test('versão mais nova que a suportada é rejeitada', () {
      expect(
        () => ProjectMigrator.migrate({'schemaVersion': 999}),
        throwsA(isA<UnsupportedSchemaException>()),
      );
    });
  });

  group('AppSettings', () {
    RecentProject recent(String id) => RecentProject(
      id: id,
      name: id,
      directory: 'C:/p/$id',
      openedAt: DateTime.utc(2026),
    );

    test('withRecent move o projeto para o topo sem duplicar', () {
      final s = const AppSettings()
          .withRecent(recent('a'))
          .withRecent(recent('b'))
          .withRecent(recent('a'));
      expect(s.recentProjects.map((r) => r.id), ['a', 'b']);
    });

    test('lista de recentes é limitada', () {
      var s = const AppSettings();
      for (var i = 0; i < 20; i++) {
        s = s.withRecent(recent('$i'));
      }
      expect(s.recentProjects.length, AppSettings.maxRecent);
      expect(s.recentProjects.first.id, '19');
    });

    test('ida e volta pelo JSON', () {
      final s = const AppSettings(
        theme: AppThemePreference.light,
        lastProjectDirectory: 'C:/p/a',
      ).withRecent(recent('a'));
      final restored = AppSettings.fromJson(
        jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>,
      );
      expect(restored.theme, AppThemePreference.light);
      expect(restored.lastProjectDirectory, 'C:/p/a');
      expect(restored.recentProjects.single.id, 'a');
    });
  });
}
