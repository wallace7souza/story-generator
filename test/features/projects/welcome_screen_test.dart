import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/app/theme/sg_theme.dart';
import 'package:story_generator/core/models/models.dart';
import 'package:story_generator/core/services/app_paths.dart';
import 'package:story_generator/features/projects/application/project_providers.dart';
import 'package:story_generator/features/projects/presentation/welcome_screen.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    AppSettings settings,
    SgColors c,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appPathsProvider.overrideWithValue(AppPaths('C:/tmp/sg')),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: MaterialApp(
          theme: buildSgTheme(c),
          home: const Scaffold(body: WelcomeScreen()),
        ),
      ),
    );
  }

  testWidgets('tela inicial sem recentes (tema escuro)', (tester) async {
    await pump(tester, const AppSettings(), SgColors.dark());
    expect(find.text('Story Generator'), findsOneWidget);
    expect(find.text('Novo projeto'), findsOneWidget);
    expect(find.text('Nenhum projeto recente'), findsOneWidget);
  });

  testWidgets('tela inicial lista recentes (tema claro)', (tester) async {
    final settings = const AppSettings().withRecent(
      RecentProject(
        id: '1',
        name: 'Promoção de Verão',
        directory: 'C:/p/1',
        openedAt: DateTime.now().toUtc(),
      ),
    );
    await pump(tester, settings, SgColors.light());
    expect(find.text('Promoção de Verão'), findsOneWidget);
    expect(find.text('Aberto agora'), findsOneWidget);
  });
}
