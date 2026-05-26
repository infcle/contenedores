#!/usr/bin/env pwsh
# setup-plane.ps1 — Descarga e instala Plane en contenedores/plane/
# Uso: .\scripts\setup-plane.ps1

$ErrorActionPreference = "Stop"
$rootDir = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
$planeDir = Join-Path $rootDir "plane"

Write-Host "🚀 Instalando Plane en $planeDir" -ForegroundColor Cyan

# Crear directorio si no existe
if (-not (Test-Path $planeDir)) {
    New-Item -ItemType Directory -Path $planeDir -Force | Out-Null
}

# Ir al directorio
Push-Location $planeDir
try {
    # Descargar setup.sh de la última release
    Write-Host "📥 Descargando setup.sh..." -ForegroundColor Yellow
    $setupUrl = "https://github.com/makeplane/plane/releases/latest/download/setup.sh"
    Invoke-WebRequest -Uri $setupUrl -OutFile "setup.sh" -UseBasicParsing

    Write-Host "✅ setup.sh descargado" -ForegroundColor Green
    Write-Host ""
    Write-Host "⚠️  Para continuar la instalación necesitás bash (Git Bash o WSL):" -ForegroundColor Yellow
    Write-Host "   1. Abrí Git Bash o WSL" -ForegroundColor White
    Write-Host "   2. cd contenedores/plane/" -ForegroundColor White
    Write-Host "   3. bash setup.sh" -ForegroundColor White
    Write-Host "   4. Opción 1 (Install)" -ForegroundColor White
    Write-Host "   5. Editar plane.env con LISTEN_HTTP_PORT=8080" -ForegroundColor White
    Write-Host "   6. bash setup.sh → Opción 2 (Start)" -ForegroundColor White
    Write-Host ""
    Write-Host "📖 Documentación: https://developers.plane.so/self-hosting/methods/docker-compose" -ForegroundColor Cyan

} finally {
    Pop-Location
}
