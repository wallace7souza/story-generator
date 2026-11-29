import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_generator/core/services/ffmpeg/ffmpeg_locator.dart';
import 'package:story_generator/core/services/ffmpeg/media_info_service.dart';

/// Usa o FFmpeg real da máquina; é ignorado se ele não estiver instalado.
Future<void> main() async {
  final tools = await FfmpegLocator().locate();
  final skip = tools == null ? 'FFmpeg não encontrado nesta máquina' : null;

  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('sg_media_'));
  tearDown(() async => dir.delete(recursive: true));

  Future<String> tone({required double seconds, String ext = 'mp3'}) async {
    final out = p.join(dir.path, 'tom.$ext');
    final r = await Process.run(tools!.ffmpeg, [
      '-v', 'error', '-y', '-f', 'lavfi',
      // 1 s de tom, depois silêncio (volume zerado após 1 s).
      '-i', 'sine=frequency=440:duration=$seconds',
      '-af', "volume='if(lt(t,1),1,0)':eval=frame",
      out,
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return out;
  }

  test('ffprobe lê duração e formato', () async {
    final info = await MediaInfoService(
      FfmpegLocator(),
    ).audioInfo(await tone(seconds: 3));
    expect(info, isNotNull);
    expect(info!.durationMs, closeTo(3000, 80));
    expect(info.codec, 'mp3');
  }, skip: skip);

  test('arquivo sem áudio retorna nulo', () async {
    final notAudio = File(p.join(dir.path, 'x.mp3'));
    await notAudio.writeAsString('isto não é áudio');
    expect(
      await MediaInfoService(FfmpegLocator()).audioInfo(notAudio.path),
      isNull,
    );
  }, skip: skip);

  test('forma de onda: som no 1º segundo, silêncio depois', () async {
    final wave = await MediaInfoService(
      FfmpegLocator(),
    ).waveform(await tone(seconds: 3, ext: 'wav'), buckets: 300);
    expect(wave, isNotNull);
    expect(wave!.durationMs, closeTo(3000, 50));
    expect(wave.peakBetween(100, 900), greaterThan(0.8));
    expect(wave.peakBetween(1200, 2900), lessThan(0.05));
  }, skip: skip);
}
