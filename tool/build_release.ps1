<#
.SYNOPSIS
  Gera o pacote MSIX do Story Generator com o FFmpeg embutido.

.EXAMPLE
  .\tool\build_release.ps1            # pacote de teste (sideload, certificado de teste)
  .\tool\build_release.ps1 -Store     # pacote para envio à Microsoft Store

.NOTES
  Para -Store, preencha antes identity_name, publisher e
  publisher_display_name em pubspec.yaml (msix_config) com os valores do
  Partner Center. Ver docs/distribuicao.md.
#>
param(
  [switch]$Store,
  [switch]$SkipTests
)
$ErrorActionPreference = "Stop"
# Ferramentas nativas escrevem progresso no stderr; o sucesso é decidido
# pelo código de saída (função Check), não pelo stderr.
function Invoke-Native([scriptblock]$Command) {
  $previous = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try { & $Command 2>&1 | ForEach-Object { "$_" } } finally { $ErrorActionPreference = $previous }
}
$root = Resolve-Path (Join-Path $PSScriptRoot "..")
Push-Location $root
try {
  function Step($text) { Write-Host "`n==> $text" -ForegroundColor Cyan }
  function Check($what) { if ($LASTEXITCODE -ne 0) { throw "$what falhou (código $LASTEXITCODE)." } }

  $ffmpegDir = Join-Path $root "third_party\ffmpeg"
  if (-not (Test-Path (Join-Path $ffmpegDir "ffmpeg.exe"))) {
    Step "Baixando FFmpeg"
    & (Join-Path $PSScriptRoot "fetch_ffmpeg.ps1")
  }

  if (-not $SkipTests) {
    Step "Testes"
    $env:STORY_GENERATOR_FFMPEG_DIR = $ffmpegDir
    Invoke-Native { flutter test --timeout 180s }; Check "flutter test"
  }

  Step "Compilando (release)"
  Invoke-Native { flutter build windows --release }; Check "flutter build windows"
  $release = Join-Path $root "build\windows\x64\runner\Release"

  Step "Embutindo FFmpeg e avisos de licença"
  $dest = Join-Path $release "ffmpeg"
  if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
  New-Item -ItemType Directory -Force $dest | Out-Null
  Copy-Item (Join-Path $ffmpegDir "*") $dest
  $licenses = Join-Path $release "licenses"
  New-Item -ItemType Directory -Force $licenses | Out-Null
  Copy-Item THIRD_PARTY_NOTICES.md $licenses
  Copy-Item assets\licenses\FFmpeg-GPLv3.txt $licenses
  Copy-Item assets\fonts\Inter-LICENSE.txt $licenses

  Step "Criando MSIX"
  $msixArgs = @("run", "msix:create")
  if ($Store) { $msixArgs += "--store" }
  Invoke-Native { dart @msixArgs }; Check "msix:create"

  $msix = Get-ChildItem (Join-Path $root "build\msix") -Filter *.msix | Sort-Object LastWriteTime | Select-Object -Last 1
  Write-Host ("`nPacote: {0} ({1:N0} MB)" -f $msix.FullName, ($msix.Length / 1MB)) -ForegroundColor Green
}
finally {
  Pop-Location
}
