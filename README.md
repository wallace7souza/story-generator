# Story Generator

Aplicativo desktop (Windows 10/11) que transforma sequências de imagens em
vídeos verticais 1080×1920 para Instagram Stories. Flutter + Dart, com FFmpeg
como processo externo. Funciona 100% offline.

## Status

| Fase | Escopo | Situação |
|---|---|---|
| 1 — Fundação | modelos, JSON, autosave, projetos, timeline, UI base | ✅ concluída |
| 2 — Imagens | importação, ordenação, propriedades, canvas, preview | ✅ concluída |
| 3 — Composição | transições, overlays, zoom, posição | ✅ concluída |
| 4 — Áudio | importação, volume, recorte, fades, loop, preview simples | ✅ concluída |
| 5 — Renderização | FFmpeg, vídeo mestre, divisão, progresso, cancelamento | ✅ concluída |
| 6 — Distribuição | MSIX / Microsoft Store | ✅ pacote pronto — falta a identidade do Partner Center |

## Pré-requisitos (desenvolvimento)

- Flutter 3.41+ (canal stable), Visual Studio 2022+ com "Desktop development with C++"
- Modo de desenvolvedor do Windows ativo (plugins usam symlinks)
- FFmpeg/FFprobe: `.\tool\fetch_ffmpeg.ps1` (baixa o build usado no pacote para
  `third_party/ffmpeg`) ou qualquer FFmpeg 7.1+ no PATH. Para forçar uma pasta:
  `$env:STORY_GENERATOR_FFMPEG_DIR = "..."`

```powershell
flutter pub get
flutter test
flutter run -d windows
.\tool\build_release.ps1      # gera build/msix/StoryGenerator.msix (ver docs/distribuicao.md)
```

## Estrutura

```
lib/
  app/             tema (tokens), design system, janela e barra de título
  core/
    models/        Project, ImageItem, OverlayItem, AudioTrack, AppSettings, migrador
    services/      AppPaths, AtomicFileWriter, ProjectRepository, AutosaveService,
                   SettingsService, AssetImporter
    timeline/      cálculo da timeline em frames (Dart puro, testado)
    utils/
  features/        projects, editor, images, overlays, audio, preview, timeline,
                   settings, export — cada uma com application/ e presentation/
test/              espelha lib/
```

## Dados no disco

```
<Documentos>/StoryGenerator/
  projects/<nome>-<id8>/
    project.json        (+ project.json.bak = última versão válida)
    assets/images|overlays|audio/
    output/
  settings/app.json
```

- Caminhos relativos ao projeto (com `/`), UUIDs e `schemaVersion` (migrações em
  `core/models/project_migrator.dart`).
- Autosave: debounce de 500 ms; gravação atômica (`.tmp` → flush → backup →
  rename) com novas tentativas quando o Windows bloqueia o arquivo.
- Se o `project.json` estiver corrompido, o app recupera do `.bak` e regrava.

## Decisões técnicas

- **Timeline em frames inteiros**: `T = Σ durações − Σ transições`. Uma transição
  é limitada à própria imagem e ao trecho livre da anterior, de modo que no máximo
  duas imagens ficam visíveis ao mesmo tempo.
- **Estado**: Riverpod (sem geração de código); modelos imutáveis escritos à mão.
- **Visual**: inspirado no macOS — fonte Inter (OFL, embutida), Mica do Windows 11,
  barra de título própria, sem ondulações Material.
- **Áudio no preview**: `audioplayers` (Media Foundation do Windows, sem DLLs
  extras). O plugin exige `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS`
  (definido em `windows/CMakeLists.txt`) para compilar com o MSVC do VS 2026.
- **Música**: `core/audio/audio_plan.dart` é a fonte única de posição, volume,
  fades e repetição — usado pelo preview e para gerar o filtro FFmpeg.
- **FFmpeg**: build GPL com libx264, distribuído como executável separado
  (exige aviso de licença GPL no pacote).
