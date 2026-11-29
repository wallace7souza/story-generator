import 'dart:convert';
import 'dart:io';

/// Resultado de uma leitura com fallback para o backup.
class ReadResult<T> {
  const ReadResult(this.value, {this.recoveredFromBackup = false});

  final T value;

  /// `true` se o arquivo principal estava corrompido e o backup foi usado.
  final bool recoveredFromBackup;
}

/// Grava arquivos de forma atômica, mantendo backup da última versão válida.
///
/// Sequência de gravação de `arquivo.json`:
/// 1. escreve `arquivo.json.tmp` e força o flush para o disco;
/// 2. copia o `arquivo.json` atual (válido) para `arquivo.json.bak`;
/// 3. renomeia `.tmp` → `arquivo.json` (substituição atômica no NTFS).
///
/// Se o processo morrer em qualquer ponto, sempre resta um arquivo íntegro:
/// o principal, o backup, ou ambos.
class AtomicFileWriter {
  const AtomicFileWriter({
    this.retries = 5,
    this.retryDelay = const Duration(milliseconds: 40),
  });

  /// Tentativas extras quando o Windows reporta o arquivo como bloqueado
  /// (antivírus, indexador, sincronização de nuvem).
  final int retries;
  final Duration retryDelay;

  static String tmpPath(String path) => '$path.tmp';
  static String backupPath(String path) => '$path.bak';

  Future<void> writeString(String path, String content) async {
    final target = File(path);
    final tmp = File(tmpPath(path));
    await target.parent.create(recursive: true);

    await _retry(() async {
      final raf = await tmp.open(mode: FileMode.writeOnly);
      try {
        await raf.writeFrom(utf8.encode(content));
        await raf.flush();
      } finally {
        await raf.close();
      }
    });

    if (await target.exists()) {
      await _retry(() => target.copy(backupPath(path)));
    }
    await _retry(() => tmp.rename(path));
  }

  Future<void> writeJson(String path, Object? json) =>
      writeString(path, const JsonEncoder.withIndent('  ').convert(json));

  /// Lê e interpreta [path]; se falhar, tenta o backup.
  ///
  /// Lança a exceção original se nenhum dos dois puder ser usado.
  Future<ReadResult<T>> readWithFallback<T>(
    String path,
    T Function(String content) parse,
  ) async {
    try {
      final content = await _retry(() => File(path).readAsString());
      return ReadResult(parse(content));
    } catch (primaryError, primaryStack) {
      final backup = File(backupPath(path));
      if (await backup.exists()) {
        try {
          final content = await backup.readAsString();
          return ReadResult(parse(content), recoveredFromBackup: true);
        } catch (_) {
          // Backup também inválido: reporta o erro original.
        }
      }
      Error.throwWithStackTrace(primaryError, primaryStack);
    }
  }

  Future<R> _retry<R>(Future<R> Function() action) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await action();
      } on FileSystemException {
        if (attempt >= retries) rethrow;
        await Future<void>.delayed(retryDelay * (attempt + 1));
      }
    }
  }
}
