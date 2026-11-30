import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Registra licenças que não vêm de pacotes Dart (FFmpeg e fonte Inter),
/// para aparecerem na tela "Licenças de terceiros".
void registerThirdPartyLicenses() {
  LicenseRegistry.addLicense(() async* {
    final ffmpeg = await rootBundle.loadString(
      'assets/licenses/FFmpeg-GPLv3.txt',
    );
    yield LicenseEntryWithLineBreaks(
      const ['FFmpeg'],
      'O Story Generator distribui o FFmpeg 9.1 (build win64-gpl-shared do '
      'projeto FFmpeg-Builds) sem modificações, como programa independente '
      'executado em processo separado.\n\n'
      'Código-fonte: https://github.com/FFmpeg/FFmpeg (release/9.1) e '
      'https://github.com/FFmpeg-Builds/FFmpeg-Builds.\n\n$ffmpeg',
    );
    final inter = await rootBundle.loadString('assets/fonts/Inter-LICENSE.txt');
    yield LicenseEntryWithLineBreaks(const ['Inter (fonte)'], inter);
  });
}
