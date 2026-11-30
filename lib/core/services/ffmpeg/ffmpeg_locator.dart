import 'dart:io';

import 'package:path/path.dart' as p;

/// Caminhos dos executáveis do FFmpeg.
class FfmpegTools {
  const FfmpegTools({
    required this.ffmpeg,
    required this.ffprobe,
    required this.source,
  });

  final String ffmpeg;
  final String ffprobe;

  /// De onde vieram (exibido nas configurações).
  final String source;
}

/// Encontra o FFmpeg, nesta ordem:
/// 0. `STORY_GENERATOR_FFMPEG_DIR`, se definida;
/// 1. embutido no app: `<pasta do exe>/ffmpeg/ffmpeg.exe` (distribuição);
/// 2. no PATH do sistema;
/// 3. instalação do winget (`Gyan.FFmpeg`), útil em desenvolvimento.
class FfmpegLocator {
  FfmpegLocator({String? executableDir, Map<String, String>? environment})
    : _exeDir = executableDir ?? p.dirname(Platform.resolvedExecutable),
      _env = environment ?? Platform.environment;

  final String _exeDir;
  final Map<String, String> _env;
  FfmpegTools? _cached;
  bool _searched = false;

  static String get _ext => Platform.isWindows ? '.exe' : '';

  Future<FfmpegTools?> locate() async {
    if (_searched) return _cached;
    _searched = true;
    return _cached = await _find();
  }

  Future<FfmpegTools?> _find() async {
    // 0. Forçado por variável de ambiente (desenvolvimento/testes)
    final forced = _env['STORY_GENERATOR_FFMPEG_DIR'];
    if (forced != null && forced.isNotEmpty) {
      final found = await _pair(forced, 'STORY_GENERATOR_FFMPEG_DIR');
      if (found != null) return found;
    }

    // 1. Embutido
    final bundled = await _pair(
      p.join(_exeDir, 'ffmpeg'),
      'embutido no aplicativo',
    );
    if (bundled != null) return bundled;

    // 2. PATH
    final pathVar = _env['PATH'] ?? _env['Path'] ?? '';
    for (final dir in pathVar.split(Platform.isWindows ? ';' : ':')) {
      if (dir.trim().isEmpty) continue;
      final found = await _pair(dir.trim(), 'PATH do sistema');
      if (found != null) return found;
    }

    // 3. winget
    final local = _env['LOCALAPPDATA'];
    if (local != null) {
      final packages = Directory(
        p.join(local, 'Microsoft', 'WinGet', 'Packages'),
      );
      if (await packages.exists()) {
        await for (final pkg in packages.list(followLinks: false)) {
          if (pkg is! Directory ||
              !p.basename(pkg.path).startsWith('Gyan.FFmpeg')) {
            continue;
          }
          await for (final build in pkg.list(followLinks: false)) {
            if (build is! Directory) continue;
            final found = await _pair(p.join(build.path, 'bin'), 'winget');
            if (found != null) return found;
          }
        }
      }
    }
    return null;
  }

  Future<FfmpegTools?> _pair(String dir, String source) async {
    final ffmpeg = p.join(dir, 'ffmpeg$_ext');
    final ffprobe = p.join(dir, 'ffprobe$_ext');
    if (await File(ffmpeg).exists() && await File(ffprobe).exists()) {
      return FfmpegTools(ffmpeg: ffmpeg, ffprobe: ffprobe, source: source);
    }
    return null;
  }
}
