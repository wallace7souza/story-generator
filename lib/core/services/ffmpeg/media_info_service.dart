import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'ffmpeg_locator.dart';

/// Informações de um arquivo de áudio.
class AudioInfo {
  const AudioInfo({
    required this.durationMs,
    this.codec,
    this.sampleRate,
    this.channels,
  });

  final int durationMs;
  final String? codec;
  final int? sampleRate;
  final int? channels;
}

/// Picos normalizados (0–1) de uma forma de onda, em blocos uniformes.
class Waveform {
  const Waveform({required this.peaks, required this.durationMs});

  final Float32List peaks;
  final int durationMs;

  /// Pico no intervalo `[fromMs, toMs)` do arquivo.
  double peakBetween(int fromMs, int toMs) {
    if (peaks.isEmpty || durationMs <= 0) return 0;
    final a = (fromMs / durationMs * peaks.length).floor().clamp(
      0,
      peaks.length - 1,
    );
    final b = (toMs / durationMs * peaks.length).ceil().clamp(
      a + 1,
      peaks.length,
    );
    var m = 0.0;
    for (var i = a; i < b; i++) {
      if (peaks[i] > m) m = peaks[i];
    }
    return m;
  }
}

/// Usa FFprobe/FFmpeg como processos externos para ler mídia.
class MediaInfoService {
  MediaInfoService(this._locator);

  final FfmpegLocator _locator;

  Future<FfmpegTools?> tools() => _locator.locate();

  /// Duração e formato via `ffprobe -show_format -show_streams`.
  Future<AudioInfo?> audioInfo(String path) async {
    final tools = await _locator.locate();
    if (tools == null) return null;
    try {
      final result = await Process.run(tools.ffprobe, [
        '-v',
        'error',
        '-select_streams',
        'a:0',
        '-show_entries',
        'format=duration:stream=codec_name,sample_rate,channels',
        '-of',
        'json',
        path,
      ], stdoutEncoding: utf8);
      if (result.exitCode != 0) return null;
      final json = jsonDecode(result.stdout as String) as Map<String, Object?>;
      final format = json['format'] as Map<String, Object?>?;
      final streams =
          (json['streams'] as List?)?.cast<Map<String, Object?>>() ?? const [];
      if (streams.isEmpty) return null; // sem faixa de áudio
      final seconds = double.tryParse('${format?['duration']}');
      if (seconds == null || seconds <= 0) return null;
      final stream = streams.first;
      return AudioInfo(
        durationMs: (seconds * 1000).round(),
        codec: stream['codec_name'] as String?,
        sampleRate: int.tryParse('${stream['sample_rate']}'),
        channels: stream['channels'] as int?,
      );
    } catch (_) {
      return null;
    }
  }

  /// Forma de onda com [buckets] picos, decodificando em mono 8 kHz.
  Future<Waveform?> waveform(String path, {int buckets = 1200}) async {
    final tools = await _locator.locate();
    if (tools == null) return null;
    try {
      const rate = 8000;
      final process = await Process.start(tools.ffmpeg, [
        '-v',
        'error',
        '-i',
        path,
        '-ac',
        '1',
        '-ar',
        '$rate',
        '-f',
        's16le',
        '-acodec',
        'pcm_s16le',
        '-',
      ]);
      unawaitedDrain(process.stderr);
      final builder = BytesBuilder(copy: false);
      await for (final chunk in process.stdout) {
        builder.add(chunk);
      }
      if (await process.exitCode != 0) return null;
      final bytes = builder.takeBytes();
      final samples = bytes.buffer.asInt16List(
        bytes.offsetInBytes,
        bytes.lengthInBytes ~/ 2,
      );
      if (samples.isEmpty) return null;

      final peaks = Float32List(buckets);
      final per = samples.length / buckets;
      var max = 1;
      for (var b = 0; b < buckets; b++) {
        final start = (b * per).floor();
        final end = ((b + 1) * per).floor().clamp(start + 1, samples.length);
        var m = 0;
        for (var i = start; i < end; i++) {
          final v = samples[i].abs();
          if (v > m) m = v;
        }
        peaks[b] = m.toDouble();
        if (m > max) max = m;
      }
      for (var b = 0; b < buckets; b++) {
        peaks[b] /= max;
      }
      return Waveform(peaks: peaks, durationMs: samples.length * 1000 ~/ rate);
    } catch (_) {
      return null;
    }
  }
}

/// Consome um stream sem guardar o conteúdo (evita travar o processo).
void unawaitedDrain(Stream<List<int>> stream) {
  stream.listen((_) {});
}
