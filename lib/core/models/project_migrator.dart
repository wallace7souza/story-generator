import '../utils/json_utils.dart';
import 'project.dart';

/// Erro lançado quando um projeto foi salvo por uma versão mais nova do app.
class UnsupportedSchemaException implements Exception {
  const UnsupportedSchemaException(this.found, this.supported);

  final int found;
  final int supported;

  @override
  String toString() =>
      'Este projeto usa o formato $found, mas esta versão do aplicativo '
      'suporta até o formato $supported. Atualize o Story Generator.';
}

/// Converte JSON de versões anteriores para o [Project.schemaVersion] atual.
///
/// Para adicionar uma migração, crie uma função `vN -> vN+1` e registre-a em
/// [_steps] com a chave `N`.
class ProjectMigrator {
  const ProjectMigrator._();

  static final Map<int, JsonMap Function(JsonMap)> _steps = {
    // Arquivos sem `schemaVersion` são tratados como versão 0 (pré-lançamento).
    0: (json) => {...json, 'schemaVersion': 1},
  };

  static JsonMap migrate(JsonMap json) {
    var version = readInt(json, 'schemaVersion', 0);
    if (version > Project.schemaVersion) {
      throw UnsupportedSchemaException(version, Project.schemaVersion);
    }
    var current = json;
    while (version < Project.schemaVersion) {
      final step = _steps[version];
      if (step == null) {
        throw StateError('Migração ausente para schemaVersion $version.');
      }
      current = step(current);
      version = readInt(current, 'schemaVersion', version + 1);
    }
    return current;
  }
}
