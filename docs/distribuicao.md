# Distribuição — MSIX / Microsoft Store

## Gerar o pacote

```powershell
.\tool\build_release.ps1            # testes + build release + MSIX de teste
.\tool\build_release.ps1 -Store     # MSIX para envio à Store (não assinado; a Store assina)
.\tool\build_release.ps1 -SkipTests # pula a suíte de testes
```

O script:

1. baixa o FFmpeg 9.1 (build oficial `win64-gpl-shared` do FFmpeg-Builds),
   verificando o SHA-256 (`tool/fetch_ffmpeg.ps1` → `third_party/ffmpeg/`);
2. roda os testes (inclusive a renderização real com esse FFmpeg);
3. compila em modo release;
4. copia `ffmpeg/` (ffmpeg.exe, ffprobe.exe e DLLs compartilhadas) e
   `licenses/` para a pasta do executável;
5. gera `build/msix/StoryGenerator.msix` com o pacote `msix`.

Tamanhos (0.1.0): pacote **≈ 95 MB**, instalado **≈ 190 MB** (FFmpeg ≈ 187 MB
dos quais o `avcodec` sozinho tem 117 MB). O pacote inclui o runtime do
Visual C++, então não exige nada instalado na máquina.

## Enviar para a Microsoft Store

1. Em [Partner Center](https://partner.microsoft.com/dashboard) → *Apps e jogos*
   → *Novo produto* → *Aplicativo MSIX ou PWA*, reserve o nome
   (ex.: "Story Generator").
2. Em *Gerenciamento de produto → Identidade do produto*, copie:
   - `Package/Identity/Name`
   - `Package/Identity/Publisher` (ex.: `CN=XXXXXXXX-...`)
   - `Package/Properties/PublisherDisplayName`
3. Em `pubspec.yaml` → `msix_config`, preencha:
   ```yaml
   identity_name: <Package/Identity/Name>
   publisher: <Package/Identity/Publisher>
   publisher_display_name: <PublisherDisplayName>
   msix_version: 0.1.0.0   # incremente a cada envio
   ```
4. Gere com `.\tool\build_release.ps1 -Store` e envie
   `build/msix/StoryGenerator.msix` na submissão.
5. Na submissão:
   - **Capacidade restrita `runFullTrust`**: justificativa sugerida — *"Aplicativo
     desktop (Win32/Flutter) que executa o FFmpeg incluído no pacote para gerar
     vídeos localmente."*
   - **Política de privacidade**: o app funciona offline e não coleta dados;
     a Store pode exigir uma URL de política mesmo assim (uma página simples
     declarando isso basta).
   - **Classificação etária**, capturas de tela (1366×768 ou maior) e descrição.

## Licenças

- O FFmpeg é GPL v3 e é distribuído **sem modificações**, como programa
  separado. O pacote inclui `licenses/THIRD_PARTY_NOTICES.md`,
  `licenses/FFmpeg-GPLv3.txt` e `ffmpeg/LICENSE.txt`/`VERSION.txt` (com a
  origem e o SHA-256 do build). O app mostra tudo em
  *Configurações → Licenças de terceiros*.
- Ao publicar, mantenha disponível o código-fonte correspondente ao FFmpeg
  distribuído (o `VERSION.txt` aponta para os repositórios oficiais).

## Testar o pacote localmente

O MSIX de teste é assinado com o certificado de testes do pacote `msix`,
que não é confiável por padrão. Duas opções:

- **Modo de desenvolvedor (sem certificado)** — registra o conteúdo do pacote
  com a identidade de app empacotado:
  ```powershell
  Copy-Item build\msix\StoryGenerator.msix $env:TEMP\sg.zip
  Expand-Archive $env:TEMP\sg.zip $env:TEMP\sg-msix
  Remove-Item $env:TEMP\sg-msix\AppxSignature.p7x, $env:TEMP\sg-msix\AppxBlockMap.xml
  Add-AppxPackage -Register $env:TEMP\sg-msix\AppxManifest.xml
  # desinstalar: Get-AppxPackage StoryGenerator.App | Remove-AppxPackage
  ```
- **Instalar o .msix** — confiar no certificado de teste (requer
  administrador) e dar duplo clique no arquivo.

### Verificado em 30/11/2026 (Windows 11, pacote registrado)

- [x] App abre com identidade de pacote (`StoryGenerator.App`).
- [x] Encontra o FFmpeg embutido (*Configurações* → "embutido no aplicativo").
- [x] Lê e grava a biblioteca em Documentos (sem virtualização).
- [x] Exporta o projeto de demonstração: 3 partes verificadas em 15 s.
- [x] Desinstalação limpa.

### Checklist para uma máquina limpa (sem Flutter/Visual Studio/FFmpeg)

Não foi possível testar numa máquina limpa daqui (Windows 11 Home não tem
Windows Sandbox). Antes de publicar, confira numa VM ou outro PC:

- [ ] Instala e abre pelo menu Iniciar.
- [ ] Ícone correto no Iniciar e na barra de tarefas.
- [ ] Efeito Mica (Windows 11) / fundo sólido (Windows 10).
- [ ] Criar projeto, importar imagens/overlay/música, preview com som.
- [ ] Exportar com divisão; arquivos tocam no celular e sobem no Instagram.
- [ ] Funciona sem internet (modo avião).
- [ ] Desinstala sem deixar o app no Iniciar (os projetos em Documentos
      permanecem, por serem do usuário).
