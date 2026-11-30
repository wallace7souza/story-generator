# Changelog

## v0.1.0 — 2026-11-30

Primeira versão do **Story Generator**: transforma sequências de imagens em
vídeos verticais 1080×1920 para Instagram Stories, 100% offline.

### Recursos

- **Projetos**: criar, abrir, recentes, salvar cópia, reabrir o último
  projeto; autosave (500 ms) com gravação atômica e backup automático.
- **Imagens** (JPG, PNG, WebP): importar pelo botão ou arrastando do
  Explorer, reordenar, duração individual, modos Preencher/Ajustar/
  Personalizado, zoom e posição (também arrastando e com a roda do mouse
  no preview).
- **Transições** por imagem: fade, dissolver e deslizar (4 direções), com
  duração individual.
- **Overlays** (PNG, JPG, WebP): camadas com tamanho, posição, zoom,
  opacidade e intervalo na timeline global; alinhamento rápido 3×3.
- **Música** (MP3, WAV, AAC, M4A): trecho, volume, fade-in/out, repetição
  automática, término junto com o vídeo, forma de onda e som no preview.
- **Exportação**: MP4 H.264/AAC, 30 fps; divisão automática em arquivos de
  até N segundos (padrão 60), cortando entre imagens e nunca no meio de uma
  transição, com música e overlays contínuos entre as partes; progresso,
  cancelamento e verificação dos arquivos.
- Interface inspirada no macOS, tema escuro e claro.

### Correções desde o desenvolvimento

- Backspace, Delete, setas e Home voltam a funcionar nos campos de texto do
  editor.

### Downloads

- `StoryGenerator-0.1.0-win64-portable.zip` — descompacte e execute
  `story_generator.exe`. Não exige instalação.
- `StoryGenerator-0.1.0-win64.msix` — pacote MSIX assinado com certificado
  de **teste**; para instalar é preciso confiar no certificado (ver
  `docs/distribuicao.md`). A versão da Microsoft Store virá depois.
- `SHA256SUMS.txt` — somas de verificação.

Requer Windows 10/11 64 bits. Inclui o FFmpeg 9.1 (GPL v3, ver
`THIRD_PARTY_NOTICES.md`).
