#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
case "${OSTYPE:-}" in
  msys*|cygwin*) ;;
  *) echo 'Use Git Bash no Windows; este aplicativo depende de Windows Forms.' >&2; exit 1 ;;
esac
command -v powershell.exe >/dev/null 2>&1 || { echo 'Windows PowerShell nao encontrado.' >&2; exit 1; }
echo 'Conferindo a instalacao externa do Cloudflare WARP...'
powershell.exe -NoProfile -NonInteractive -Command '$p = Join-Path $env:ProgramFiles "Cloudflare\Cloudflare WARP\warp-cli.exe"; if (-not (Test-Path -LiteralPath $p)) { Write-Error "Instale o Cloudflare WARP pelo fornecedor antes de continuar."; exit 1 }; Write-Output "Pre-requisitos encontrados."'
echo 'Nenhuma configuracao de VPN foi alterada. Para usar, execute Abrir WARP Split.bat.'
