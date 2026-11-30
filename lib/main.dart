import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/licenses.dart';
import 'app/window/app_window.dart';
import 'core/services/app_paths.dart';
import 'core/services/project_repository.dart';
import 'core/services/settings_service.dart';
import 'features/projects/application/project_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerThirdPartyLicenses();
  await AppWindow.initialize();

  final paths = await AppPaths.resolve();
  await paths.ensureCreated();

  final settings = await SettingsService(paths: paths).load();

  // Recuperação: reabre o projeto que estava aberto quando o app foi fechado.
  LoadedProject? initialProject;
  final last = settings.lastProjectDirectory;
  if (last != null) {
    try {
      initialProject = await ProjectRepository(paths: paths).open(last);
    } catch (_) {
      initialProject = null; // pasta removida ou ilegível: volta à tela inicial
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        appPathsProvider.overrideWithValue(paths),
        initialSettingsProvider.overrideWithValue(settings),
        initialProjectProvider.overrideWithValue(initialProject),
      ],
      child: const StoryGeneratorApp(),
    ),
  );
}
