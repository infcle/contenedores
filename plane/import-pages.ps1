<#
.SYNOPSIS
    Importa REQUERIMIENTOS_V2.md como Pages (wiki) en Plane.
    Crea una página principal y sub-páginas por cada sección.
#>

$ErrorActionPreference = "Stop"
$ProjectName = "kbi_billing_doc"
$ModulePath = Join-Path $PSScriptRoot "plane-api.psm1"
Import-Module $ModulePath -Force

# ─── 1. Encontrar el proyecto DOC ─────────────────────────────────────────────

Write-Host "🔍 Buscando proyecto '$ProjectName'..." -ForegroundColor Yellow
$projects = Get-PlaneProjects
if (-not $projects) {
    Write-Host "❌ No se pudo obtener la lista de proyectos" -ForegroundColor Red
    exit 1
}

$docProject = $projects | Where-Object { $_.name -eq $ProjectName }
if (-not $docProject) {
    Write-Host "❌ No se encontró el proyecto '$ProjectName'" -ForegroundColor Red
    Write-Host "   Proyectos disponibles: $($projects.name -join ', ')" -ForegroundColor Yellow
    exit 1
}

$docId = $docProject.id
Write-Host "✅ Proyecto encontrado: $ProjectName ($docId)" -ForegroundColor Green

# ─── 2. Leer el archivo markdown ──────────────────────────────────────────────

$mdFile = Join-Path (Split-Path $PSScriptRoot -Parent) "docs\requerimientos\REQUERIMIENTOS_V2.md"
if (-not (Test-Path $mdFile)) {
    # Try relative from workspace
    $mdFile = "E:\Facturacion_electronica\docs\requerimientos\REQUERIMIENTOS_V2.md"
}
Write-Host "📖 Leyendo: $mdFile" -ForegroundColor Yellow
$rawMd = Get-Content $mdFile -Raw

# ─── 3. Extraer título principal y líneas ─────────────────────────────────────

$lines = Get-Content $mdFile
$mainTitle = if ($lines[0] -match '^# (.+)') { $matches[1] } else { "REQUERIMIENTOS V2" }
Write-Host "📄 Título principal: $mainTitle" -ForegroundColor Cyan

# ─── 4. Dividir en secciones por ## ────────────────────────────────────────────

$sections = @()
$currentSection = @{title=""; lines=@()}
$sectionIndex = 0

foreach ($line in $lines) {
    if ($line -match '^## (.+)$' -and $sectionIndex -gt 0) {
        # Save previous section
        $sections += @{
            title = $currentSection.title
            content = ($currentSection.lines -join "`n")
        }
        $currentSection = @{title=$matches[1]; lines=@()}
    } elseif ($line -match '^## (.+)$' -and $sectionIndex -eq 0) {
        # Skip the first ## (it's right after the title, not a real section)
        $sectionIndex++
        continue
    }
    $currentSection.lines += $line
    $sectionIndex++
}
# Add last section
$sections += @{
    title = $currentSection.title
    content = ($currentSection.lines -join "`n")
}

Write-Host "📑 Secciones encontradas: $($sections.Count)" -ForegroundColor Cyan
$sections | ForEach-Object { Write-Host "   - $($_.title)" -ForegroundColor Gray }

# ─── 5. Convertir markdown a HTML y crear páginas ─────────────────────────────

function Convert-MdToHtml($md) {
    $html = $md | ConvertFrom-Markdown | Select-Object -ExpandProperty Html
    return $html
}

# 5. Convertir markdown a HTML y crear páginas individuales
# NOTA: El parámetro 'parent' para anidar páginas tiene un bug en Plane v1.3.1
# que causa 404 (ObjectDoesNotExist). Creamos páginas independientes por ahora.

Write-Host "`n📝 Creando páginas por sección..." -ForegroundColor Yellow

# Primero las páginas grandes: crear el documento completo como página
Write-Host "`n📄 Documento completo..." -ForegroundColor Cyan
$fullHtml = $rawMd | ConvertFrom-Markdown | Select-Object -ExpandProperty Html
$result = New-PlanePage -ProjectId $docId -Name $mainTitle -DescriptionHtml $fullHtml
if ($result) { Write-Host "   ✅ Creada: $($result.id)" -ForegroundColor Green }

# Luego cada sección como página individual
$createdCount = 0
foreach ($sec in $sections) {
    if ([string]::IsNullOrWhiteSpace($sec.title)) { continue }

    $cleanTitle = $sec.title.Trim()
    $secHtml = Convert-MdToHtml($sec.content)

    # Skip if content is too minimal
    if ([string]::IsNullOrWhiteSpace($secHtml)) { continue }

    Write-Host "  → $cleanTitle..." -ForegroundColor Cyan
    $result = New-PlanePage -ProjectId $docId -Name $cleanTitle -DescriptionHtml $secHtml
    if ($result) {
        Write-Host "    ✅ Creada" -ForegroundColor Green
        $createdCount++
    } else {
        Write-Host "    ❌ Falló" -ForegroundColor Red
    }
}

Write-Host "`n📊 Resumen: $createdCount páginas creadas" -ForegroundColor Yellow

Write-Host "`n🎉 Importación completada!" -ForegroundColor Green
Write-Host "   Revisa en: http://localhost:8080/fel-bolivia/project/$docId/pages" -ForegroundColor Cyan
