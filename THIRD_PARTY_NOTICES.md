# Avisos de terceiros

O Story Generator inclui ou usa os seguintes componentes de terceiros.

## FFmpeg

- **Versão:** 9.1 — build `ffmpeg-n9.1-latest-win64-gpl-shared` do projeto
  [FFmpeg-Builds](https://github.com/FFmpeg-Builds/FFmpeg-Builds).
- **Licença:** GNU General Public License v3 (texto completo em
  `licenses/FFmpeg-GPLv3.txt`). O build inclui bibliotecas sob GPL, como o
  x264.
- **Uso:** `ffmpeg.exe` e `ffprobe.exe` são programas independentes,
  distribuídos sem modificações na pasta `ffmpeg/` e executados como
  processos externos pelo Story Generator.
- **Código-fonte:** https://github.com/FFmpeg/FFmpeg (tag/branch `release/9.1`)
  e os scripts de compilação em https://github.com/FFmpeg-Builds/FFmpeg-Builds.
  Mediante solicitação, uma cópia do código-fonte correspondente ao binário
  distribuído é fornecida.

## Inter (fonte)

- **Autor:** Rasmus Andersson — https://rsms.me/inter
- **Licença:** SIL Open Font License 1.1 (`assets/fonts/Inter-LICENSE.txt`).

## Flutter e pacotes Dart

O aplicativo é construído com Flutter (licença BSD-3-Clause) e pacotes do
pub.dev (flutter_riverpod, window_manager, flutter_acrylic, file_selector,
desktop_drop, audioplayers, path_provider, path, uuid, cupertino_icons),
cada um com sua licença (BSD, MIT ou Apache 2.0). A lista completa, com os
textos das licenças, está em **Configurações → Licenças de terceiros**.
