<#
.SYNOPSIS
  Baixa o FFmpeg (build oficial GPL "shared" do projeto FFmpeg-Builds),
  verifica o SHA-256 e extrai para third_party/ffmpeg.

.DESCRIPTION
  O build "shared" usa as mesmas DLLs para ffmpeg.exe e ffprobe.exe,
  reduzindo o pacote final. Versão fixada em 9.1 (a validada nos testes).
#>
param(
  [string]$Version = "9.1",
  [string]$Destination = (Join-Path $PSScriptRoot "..\third_party\ffmpeg")
)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$base = "https://github.com/FFmpeg-Builds/FFmpeg-Builds/releases/download/latest"
$zipName = "ffmpeg-n$Version-latest-win64-gpl-shared-$Version.zip"
$work = Join-Path ([IO.Path]::GetTempPath()) ("sg-ffmpeg-" + [Guid]::NewGuid())
New-Item -ItemType Directory -Force $work | Out-Null

try {
  Write-Host "Baixando $zipName..."
  Invoke-WebRequest "$base/$zipName" -OutFile (Join-Path $work $zipName)
  Invoke-WebRequest "$base/checksums.sha256" -OutFile (Join-Path $work "checksums.sha256")

  $expected = (Get-Content (Join-Path $work "checksums.sha256") |
    Where-Object { $_ -match [regex]::Escape($zipName) } |
    Select-Object -First 1) -split '\s+' | Select-Object -First 1
  if (-not $expected) { throw "Checksum de $zipName não encontrado." }
  $actual = (Get-FileHash (Join-Path $work $zipName) -Algorithm SHA256).Hash
  if ($actual -ne $expected.ToUpper()) {
    throw "SHA-256 não confere para $zipName (esperado $expected, obtido $actual)."
  }
  Write-Host "SHA-256 verificado."

  $extract = Join-Path $work "x"
  Expand-Archive (Join-Path $work $zipName) -DestinationPath $extract
  $root = Get-ChildItem $extract -Directory | Select-Object -First 1

  if (Test-Path $Destination) { Remove-Item $Destination -Recurse -Force }
  New-Item -ItemType Directory -Force $Destination | Out-Null
  # Só o necessário: ffmpeg, ffprobe e as DLLs compartilhadas (sem ffplay).
  Get-ChildItem (Join-Path $root.FullName "bin") |
    Where-Object { $_.Name -ne "ffplay.exe" } |
    Copy-Item -Destination $Destination
  Copy-Item (Join-Path $root.FullName "LICENSE.txt") (Join-Path $Destination "LICENSE.txt")
  Set-Content (Join-Path $Destination "VERSION.txt") `
    "Build: $zipName`nOrigem: $base/$zipName`nSHA-256: $actual`nCódigo-fonte: https://github.com/FFmpeg/FFmpeg/tree/release/$Version e https://github.com/FFmpeg-Builds/FFmpeg-Builds" `
    -Encoding utf8

  $size = (Get-ChildItem $Destination | Measure-Object Length -Sum).Sum / 1MB
  Write-Host ("FFmpeg pronto em {0} ({1:N0} MB)." -f (Resolve-Path $Destination), $size)
}
finally {
  Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}
