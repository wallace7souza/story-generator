import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_generator/core/services/atomic_file_writer.dart';

void main() {
  late Directory dir;
  const writer = AtomicFileWriter();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('sg_atomic_');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('primeira gravação cria o arquivo sem backup nem temporário', () async {
    final path = p.join(dir.path, 'a.json');
    await writer.writeString(path, '{"v":1}');
    expect(await File(path).readAsString(), '{"v":1}');
    expect(await File(AtomicFileWriter.backupPath(path)).exists(), isFalse);
    expect(await File(AtomicFileWriter.tmpPath(path)).exists(), isFalse);
  });

  test('gravação seguinte substitui e guarda a versão anterior', () async {
    final path = p.join(dir.path, 'a.json');
    await writer.writeString(path, '{"v":1}');
    await writer.writeString(path, '{"v":2}');
    expect(await File(path).readAsString(), '{"v":2}');
    expect(
      await File(AtomicFileWriter.backupPath(path)).readAsString(),
      '{"v":1}',
    );
  });

  test('preserva caracteres acentuados (UTF-8)', () async {
    final path = p.join(dir.path, 'ação', 'projeto.json');
    await writer.writeString(path, '{"nome":"Promoção"}');
    expect(await File(path).readAsString(), '{"nome":"Promoção"}');
  });

  test(
    'readWithFallback usa o backup se o principal estiver corrompido',
    () async {
      final path = p.join(dir.path, 'a.json');
      await writer.writeString(path, '{"v":1}');
      await writer.writeString(path, '{"v":2}');
      await File(path).writeAsString('{"v": TRUNCADO');

      final result = await writer.readWithFallback(path, _parseV);
      expect(result.value, 1);
      expect(result.recoveredFromBackup, isTrue);
    },
  );

  test('readWithFallback usa o backup se o principal sumiu', () async {
    final path = p.join(dir.path, 'a.json');
    await writer.writeString(path, '{"v":1}');
    await writer.writeString(path, '{"v":2}');
    await File(path).delete();

    final result = await writer.readWithFallback(path, _parseV);
    expect(result.value, 1);
    expect(result.recoveredFromBackup, isTrue);
  });

  test('readWithFallback relança o erro se nada for recuperável', () async {
    final path = p.join(dir.path, 'a.json');
    await File(path).writeAsString('corrompido');
    expect(
      () => writer.readWithFallback(path, _parseV),
      throwsA(isA<FormatException>()),
    );
  });
}

int _parseV(String text) {
  final match = RegExp(r'^\{"v":(\d+)\}$').firstMatch(text);
  if (match == null) throw const FormatException('inválido');
  return int.parse(match.group(1)!);
}
