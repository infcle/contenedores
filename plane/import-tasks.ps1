<#
.SYNOPSIS
    Importa proyectos, cycles e issues del ROADMAP + Plan de Migración UI a Plane.

.DESCRIPTION
    Automatiza la creación del workspace FEL-Bolivia con 4 proyectos,
    cycles (sprints) por proyecto, y todas las tareas del ROADMAP
    + Plan de Migración UI como issues en Plane.
#>

param(
    [string]$PlaneUrl = "http://localhost:8080",
    [string]$Email = "infcle@gmail.com",
    [string]$Password = $env:PLANE_PASSWORD,
    [switch]$DryRun
)

# ────────────────────────────── Helper Functions ──────────────────────────────

function Get-CsrfToken {
    $resp = Invoke-WebRequest -Uri "$PlaneUrl/auth/get-csrf-token/" -UseBasicParsing
    return ($resp.Content | ConvertFrom-Json).csrf_token
}

function Login-Plane {
    param([string]$csrfToken)
    $body = "email=$Email&password=$Password"
    $headers = @{
        "Content-Type"  = "application/x-www-form-urlencoded"
        "X-CSRFToken"   = $csrfToken
        "Cookie"        = "csrftoken=$csrfToken"
        "Referer"       = "$PlaneUrl/"
    }
    try {
        $null = Invoke-WebRequest -Uri "$PlaneUrl/auth/sign-in/" -Method POST -Body $body `
            -Headers $headers -UseBasicParsing -MaximumRedirection 0 -SessionVariable session
    } catch {
        # 302 is expected — session cookie is set in the response
    }
    return $session
}

function Invoke-PlaneApi {
    param(
        [string]$Method = "GET",
        [string]$Path,
        $Body = $null,
        [switch]$Raw
    )
    $url = "$PlaneUrl$Path"
    $params = @{
        Uri         = $url
        Method      = $Method
        UseBasicParsing = $true
        WebSession  = $Session
    }
    if ($Body) {
        $params["Body"] = ($Body | ConvertTo-Json -Depth 10)
        $params["ContentType"] = "application/json"
    }
    try {
        $resp = Invoke-WebRequest @params
        $content = $resp.Content
        if (-not $Raw -and $content) {
            return $content | ConvertFrom-Json
        }
        return $content
    }
    catch {
        $statusCode = $_.Exception.Response.StatusCode.value__
        $errMsg = $_.ErrorDetails.Message
        Write-Warning "API $Method $Path → $statusCode : $errMsg"
        return $null
    }
}

# ────────────────────────────── Authenticate ──────────────────────────────────

Write-Host "🔑 Autenticando en Plane..." -ForegroundColor Cyan
$csrf = Get-CsrfToken
$Session = Login-Plane -csrfToken $csrf
if (-not $Session) {
    Write-Error "No se pudo autenticar. Revisa credenciales."
    exit 1
}
Write-Host "✅ Autenticado correctamente" -ForegroundColor Green

# ────────────────────────────── Projects ─────────────────────────────────────

$projectDefs = @(
    @{ name = "kbi_billing_ui";     identifier = "KBI"; description = "Frontend Angular — Plan de Migración UI, Tailwind CSS, componentes" },
    @{ name = "kb_billing_api";     identifier = "API"; description = "Backend Spring Boot — Core facturación, SIAT, contingencia, reportes" },
    @{ name = "kbi_billing_doc";    identifier = "DOC"; description = "Documentación técnica y de usuario" },
    @{ name = "kbi_billing_ops";    identifier = "OPS"; description = "Operaciones e infraestructura — Docker, K8s, CI/CD, monitoreo" }
)

Write-Host "`n📦 Creando proyectos en fel-bolivia..." -ForegroundColor Cyan
$projects = @{}
foreach ($p in $projectDefs) {
    if ($DryRun) { Write-Host "  [DRY-RUN] Crear proyecto: $($p.name) ($($p.identifier))"; continue }

    $existing = Invoke-PlaneApi -Path "/api/workspaces/fel-bolivia/projects/" -Raw
    # Try to find existing by identifier check
    $check = Invoke-PlaneApi -Path "/api/workspaces/fel-bolivia/projects/?search=$($p.identifier)" -Raw
    if ($check -and $check -ne "[]" -and $check -match $p.identifier) {
        Write-Host "  ⏩ $($p.name) ya existe, omitiendo" -ForegroundColor Yellow
        continue
    }

    $result = Invoke-PlaneApi -Method POST -Path "/api/workspaces/fel-bolivia/projects/" -Body @{
        name        = $p.name
        identifier  = $p.identifier
        description = $p.description
    }
    if ($result) {
        Write-Host "  ✅ $($p.name) → ID: $($result.id)" -ForegroundColor Green
        $projects[$p.identifier] = $result.id
    } else {
        Write-Host "  ❌ $($p.name) — error al crear" -ForegroundColor Red
    }
    Start-Sleep -Milliseconds 500
}

# ────────────────────────────── Cycles (Sprints) ─────────────────────────────

Write-Host "`n🔄 Creando cycles (sprints) por proyecto..." -ForegroundColor Cyan

$cycleDefs = @(
    # Fase 1: Core Facturación (Jun 1 - Jun 28, 2026)
    @{ project = "API"; name = "Fase 1 — Core Facturación (SOAP, CUF, firma, emisión)";
       start = "2026-06-01"; end = "2026-06-28"; description = "Cliente SOAP SIAT, CUF Módulo 11, firma XML, flujo de emisión, UI listado, anulación" },
    # Fase 2: Contingencia (Jun 29 - Jul 12, 2026)
    @{ project = "API"; name = "Fase 2 — Contingencia (Eventos, Paquetes)";
       start = "2026-06-29"; end = "2026-07-12"; description = "Eventos significativos, UI contingencia, paquetes GZIP, transición online/offline" },
    # Fase 3: Homologación (Jul 13 - Jul 26, 2026)
    @{ project = "API"; name = "Fase 3 — Homologación + Notificaciones";
       start = "2026-07-13"; end = "2026-07-26"; description = "Certificado digital UI, homologación productos SIN, PDF+QR, notificación email" },
    # Fase 4: Mejoras (Jul 27 - Ago 9, 2026)
    @{ project = "API"; name = "Fase 4 — Mejoras y Calidad";
       start = "2026-07-27"; end = "2026-08-09"; description = "Retry con backoff, retención 8 años, auditoría, monitoreo, tests" },
    # Migración UI (Plan de Migración — ~5 días)
    @{ project = "KBI"; name = "Plan de Migración UI — Tailwind CSS";
       start = "2026-05-28"; end = "2026-06-05"; description = "7 fases de migración a Tailwind CSS + Angular Elements" }
)

foreach ($cycle in $cycleDefs) {
    $projId = $projects[$cycle.project]
    if (-not $projId) {
        Write-Host "  ⚠️  Proyecto $($cycle.project) no encontrado, omitiendo cycle" -ForegroundColor Yellow
        continue
    }
    if ($DryRun) { Write-Host "  [DRY-RUN] Cycle: $($cycle.name) en $($cycle.project)"; continue }

    $result = Invoke-PlaneApi -Method POST -Path "/api/workspaces/fel-bolivia/projects/$projId/cycles/" -Body @{
        name                = $cycle.name
        description         = $cycle.description
        start_date          = $cycle.start
        end_date            = $cycle.end
        sort_order          = 10000
    }
    if ($result) {
        Write-Host "  ✅ $($cycle.name) → ID: $($result.id)" -ForegroundColor Green
    } else {
        Write-Host "  ❌ $($cycle.name) — error" -ForegroundColor Red
    }
    Start-Sleep -Milliseconds 300
}

# ────────────────────────────── Issues: Plan de Migración UI ─────────────────

Write-Host "`n📋 Creando issues — Plan de Migración UI (kbi_billing_ui)..." -ForegroundColor Cyan

$projKbi = $projects["KBI"]

# Primero obtener los state IDs del proyecto
$states = $null
if ($projKbi) {
    $states = Invoke-PlaneApi -Path "/api/workspaces/fel-bolivia/projects/$projKbi/states/"
}

# Helper para crear issue
function Add-Issue {
    param($ProjectId, $Name, $Description, $Priority = "medium", $StateName = "Todo", $Labels = @(), $CycleId = $null)

    if ($DryRun) { Write-Host "    [DRY-RUN] Issue: $Name"; return }

    $stateId = $null
    if ($states) {
        $match = $states | Where-Object { $_.name -eq $StateName }
        if ($match) { $stateId = $match.id }
    }

    $body = @{
        name        = $Name
        description = $Description
        priority    = $Priority  # "urgent", "high", "medium", "low", "none"
        state       = $stateId
    }
    if ($Labels.Count -gt 0) { $body.labels_list = $Labels }
    if ($CycleId) { $body.cycle = $CycleId }

    $result = Invoke-PlaneApi -Method POST -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/issues/" -Body $body
    if ($result) {
        Write-Host "    ✅ $Name → #$($result.sequence_id)" -ForegroundColor Green
    }
    Start-Sleep -Milliseconds 200
}

# Obtener el cycle de migración UI
$migCycle = $null
if ($projKbi) {
    $cycles = Invoke-PlaneApi -Path "/api/workspaces/fel-bolivia/projects/$projKbi/cycles/"
    if ($cycles -is [array]) {
        $migCycle = ($cycles | Where-Object { $_.name -like "*Migración*" } | Select-Object -First 1).id
    }
}

if ($projKbi) {
    # Fase 1
    Add-Issue -ProjectId $projKbi -Priority "high" -Name "Fase 1: Configuración Inicial Tailwind CSS" `
        -Description "Instalación de Tailwind CSS, eliminación de estilos legacy, configuración de colores y mapeo de tokens existentes al sistema de Tailwind." `
        -Labels @("migracion", "config") -CycleId $migCycle

    # Fase 2
    Add-Issue -ProjectId $projKbi -Priority "high" -Name "Fase 2: Layout & Shell" `
        -Description "Adicionar footer, refactorizar sidebar, navbar, menú móvil y lógica del Modo Oscuro. main-layout.ts, navbar.ts, sidebar.ts, footer.ts" `
        -Labels @("migracion", "layout") -CycleId $migCycle

    # Fase 3
    Add-Issue -ProjectId $projKbi -Priority "high" -Name "Fase 3: Primitivas Globales" `
        -Description "Crear clases base en Sass para botones, alertas, badges e inputs. Archivo _app-ui.scss" `
        -Labels @("migracion", "design-system") -CycleId $migCycle

    # Fase 4
    Add-Issue -ProjectId $projKbi -Priority "medium" -Name "Fase 4: Componentes Compartidos" `
        -Description "Rediseñar tarjetas de búsqueda y tablas con scroll responsivo para celulares. page-header, search-card, table-card components" `
        -Labels @("migracion", "shared") -CycleId $migCycle

    # Fase 5 - Lote A
    Add-Issue -ProjectId $projKbi -Priority "medium" -Name "Fase 5A: Features — Sucursales, Puntos de Venta, Clientes" `
        -Description "Migración a Tailwind de los módulos branches/, sales-points/, clientes/" `
        -Labels @("migracion", "features") -CycleId $migCycle

    # Fase 5 - Lote B
    Add-Issue -ProjectId $projKbi -Priority "medium" -Name "Fase 5B: Features — Dashboard, Configuración" `
        -Description "Migración a Tailwind de dashboard/ y configuration/" `
        -Labels @("migracion", "features") -CycleId $migCycle

    # Fase 5 - Lote C
    Add-Issue -ProjectId $projKbi -Priority "medium" -Name "Fase 5C: Features — CUIS, CUFD, Paramétricas, SIAT Token" `
        -Description "Migración a Tailwind de cuis/, cufd/, parametric/, siat-token/" `
        -Labels @("migracion", "features") -CycleId $migCycle

    # Fase 5 - Lote D
    Add-Issue -ProjectId $projKbi -Priority "medium" -Name "Fase 5D: Features — Facturación" `
        -Description "Migración a Tailwind del módulo facturación/*" `
        -Labels @("migracion", "features") -CycleId $migCycle

    # Fase 6
    Add-Issue -ProjectId $projKbi -Priority "low" -Name "Fase 6: Angular Elements (Web Component)" `
        -Description "Empaquetar el módulo de facturación como Web Component único (kbi-facturacion-element.js). Ajustes en angular.json." `
        -Labels @("migracion", "angular-elements") -CycleId $migCycle

    # Fase 7
    Add-Issue -ProjectId $projKbi -Priority "low" -Name "Fase 7: Tests y Ajustes" `
        -Description "Pruebas en celulares, tablets, control de contraste, compatibilidad de navegadores. Toda la aplicación." `
        -Labels @("migracion", "testing") -CycleId $migCycle
}

# ────────────────────────────── Issues: ROADMAP Fase 1-4 ─────────────────────

if ($projects["API"]) {
    $projApi = $projects["API"]
    $apiCycles = Invoke-PlaneApi -Path "/api/workspaces/fel-bolivia/projects/$projApi/cycles/"
    $c1 = $null; $c2 = $null; $c3 = $null; $c4 = $null
    if ($apiCycles -is [array]) {
        $c1 = ($apiCycles | Where-Object { $_.name -like "*Fase 1*" } | Select-Object -First 1).id
        $c2 = ($apiCycles | Where-Object { $_.name -like "*Fase 2*" } | Select-Object -First 1).id
        $c3 = ($apiCycles | Where-Object { $_.name -like "*Fase 3*" } | Select-Object -First 1).id
        $c4 = ($apiCycles | Where-Object { $_.name -like "*Fase 4*" } | Select-Object -First 1).id
    }

    Write-Host "`n📋 Creando issues — ROADMAP Fase 1 (Core Facturación)..." -ForegroundColor Cyan

    # Fase 1
    Add-Issue -ProjectId $projApi -Priority "high" -Name "Cliente SOAP SIAT" `
        -Description "Conectar con servicios del SIN: SolicitudCUIS, SolicitudCUFD, RecepciónFactura, RecepciónPaqueteFactura, AnulaciónFactura, etc. Esfuerzo: 3-5 días. Dependencias: ninguna." `
        -Labels @("fase1", "soap") -CycleId $c1

    Add-Issue -ProjectId $projApi -Priority "high" -Name "Algoritmo CUF (Módulo 11)" `
        -Description "Cálculo puro en Java del Código Único de Facturación. Implementación testeable con el algoritmo Módulo 11. Esfuerzo: 1 día. Dependencias: ninguna." `
        -Labels @("fase1", "cuf") -CycleId $c1

    Add-Issue -ProjectId $projApi -Priority "high" -Name "Firma Digital XML" `
        -Description "Canonicalización XML, SHA256, RSA, XAdES. Integración con DigitalCertificate (✅). Esfuerzo: 3-5 días. Dependencias: DigitalCertificate entity." `
        -Labels @("fase1", "firma") -CycleId $c1

    Add-Issue -ProjectId $projApi -Priority "high" -Name "Flujo de Emisión" `
        -Description "Generar XML → Firmar → Enviar al SIN → Almacenar resultado. End-to-end del core de facturación. Esfuerzo: 5-7 días. Dependencias: SOAP client, CUF, Firma, Invoice backend (✅)." `
        -Labels @("fase1", "emision") -CycleId $c1

    Add-Issue -ProjectId $projApi -Priority "medium" -Name "UI Listado de Facturas" `
        -Description "Tabla con filtros, paginación, estado SIN. Esfuerzo: 2-3 días. Dependencias: Invoice backend (✅), Flujo de emisión." `
        -Labels @("fase1", "ui") -CycleId $c1

    Add-Issue -ProjectId $projApi -Priority "medium" -Name "Anulación / Reversión" `
        -Description "Envío de anulación al SIN + UI. Esfuerzo: 2-3 días. Dependencias: SOAP client, Flujo de emisión." `
        -Labels @("fase1", "anulacion") -CycleId $c1

    Write-Host "`n📋 Creando issues — ROADMAP Fase 2 (Contingencia)..." -ForegroundColor Cyan

    # Fase 2
    Add-Issue -ProjectId $projApi -Priority "medium" -Name "Flujo de Eventos Significativos" `
        -Description "Detectar pérdida de conexión, activar modo offline. Esfuerzo: 3-5 días. Dependencias: SignificantEvent (✅)." `
        -Labels @("fase2", "contingencia") -CycleId $c2

    Add-Issue -ProjectId $projApi -Priority "medium" -Name "UI Eventos Significativos" `
        -Description "Gestión completa de eventos (hoy solo sync). Esfuerzo: 2-3 días. Dependencias: Flujo de eventos significativos." `
        -Labels @("fase2", "ui") -CycleId $c2

    Add-Issue -ProjectId $projApi -Priority "medium" -Name "Envío de Paquetes (GZIP)" `
        -Description "Empaquetar facturas offline, GZIP, enviar al SIN. Esfuerzo: 3-5 días. Dependencias: InvoicePackage (✅), SOAP client." `
        -Labels @("fase2", "paquetes") -CycleId $c2

    Add-Issue -ProjectId $projApi -Priority "low" -Name "Transición Online/Offline" `
        -Description "Detección automática + cambio de modo. Esfuerzo: 2-3 días. Dependencias: Flujo de eventos significativos." `
        -Labels @("fase2", "transicion") -CycleId $c2

    Write-Host "`n📋 Creando issues — ROADMAP Fase 3 (Homologación)..." -ForegroundColor Cyan

    # Fase 3
    Add-Issue -ProjectId $projApi -Priority "medium" -Name "UI Certificado Digital" `
        -Description "Carga y gestión de certificados digitales. Esfuerzo: 2-3 días. Dependencias: DigitalCertificate (✅)." `
        -Labels @("fase3", "certificado") -CycleId $c3

    Add-Issue -ProjectId $projApi -Priority "medium" -Name "Homologación Productos SIN" `
        -Description "Mapeo de producto interno → código SIN. Esfuerzo: 3-5 días. Dependencias: SiatProductService (✅)." `
        -Labels @("fase3", "homologacion") -CycleId $c3

    Add-Issue -ProjectId $projApi -Priority "medium" -Name "Generación PDF + QR" `
        -Description "PDF de factura con código QR. Esfuerzo: 3-5 días. Dependencias: Invoice backend (✅), Firma XML." `
        -Labels @("fase3", "pdf") -CycleId $c3

    Add-Issue -ProjectId $projApi -Priority "low" -Name "Notificación por Email" `
        -Description "Envío automático de factura por correo. Esfuerzo: 2-3 días. Dependencias: PDF+QR, Customer (✅)." `
        -Labels @("fase3", "email") -CycleId $c3

    Write-Host "`n📋 Creando issues — ROADMAP Fase 4 (Mejoras)..." -ForegroundColor Cyan

    # Fase 4
    Add-Issue -ProjectId $projApi -Priority "low" -Name "Retry Logic con Backoff Exponencial" `
        -Description "Para llamadas SIN. Esfuerzo: 2-3 días." `
        -Labels @("fase4", "calidad") -CycleId $c4

    Add-Issue -ProjectId $projApi -Priority "low" -Name "Política de Retención (8 años)" `
        -Description "Archivo + backup de facturas. Esfuerzo: 3-5 días." `
        -Labels @("fase4", "calidad") -CycleId $c4

    Add-Issue -ProjectId $projApi -Priority "low" -Name "Auditoría de Operaciones Críticas" `
        -Description "Log inmutable de operaciones. Esfuerzo: 2-3 días." `
        -Labels @("fase4", "calidad") -CycleId $c4

    Add-Issue -ProjectId $projApi -Priority "low" -Name "Monitoreo y Alertas" `
        -Description "Métricas de emisión, errores SIN. Esfuerzo: 3-5 días." `
        -Labels @("fase4", "calidad") -CycleId $c4

    Add-Issue -ProjectId $projApi -Priority "low" -Name "Cobertura de Tests" `
        -Description "Tests backend + frontend (continuo)." `
        -Labels @("fase4", "testing") -CycleId $c4
}

# ────────────────────────────── Issues: Documentación y Ops ──────────────────

if ($projects["DOC"]) {
    $projDoc = $projects["DOC"]
    Write-Host "`n📋 Creando issues — Documentación..." -ForegroundColor Cyan

    Add-Issue -ProjectId $projDoc -Priority "medium" -Name "Documentación de Arquitectura" `
        -Description "Diagramas C4, decisiones arquitectónicas, stack tecnológico." -Labels @("docs", "arquitectura")

    Add-Issue -ProjectId $projDoc -Priority "medium" -Name "Manual de Despliegue" `
        -Description "Docker Compose, K8s, variables de entorno, troubleshooting." -Labels @("docs", "ops")

    Add-Issue -ProjectId $projDoc -Priority "low" -Name "Wiki en Plane Pages" `
        -Description "Importar REQUERIMIENTOS_V2.md como páginas en Plane + documentación de usuario." -Labels @("docs", "wiki")
}

if ($projects["OPS"]) {
    $projOps = $projects["OPS"]
    Write-Host "`n📋 Creando issues — Operaciones..." -ForegroundColor Cyan

    Add-Issue -ProjectId $projOps -Priority "high" -Name "Migrar Plane a Servidor con Docker Compose" `
        -Description "Evaluar servidor, copiar contenedores/plane/, ajustar dominios." -Labels @("ops", "plane")

    Add-Issue -ProjectId $projOps -Priority "medium" -Name "Evaluar K8s para Producción" `
        -Description "Minikube/K3s local, luego K8s en servidor. Comparar con Docker Compose." -Labels @("ops", "k8s")

    Add-Issue -ProjectId $projOps -Priority "medium" -Name "Configurar CI/CD con Drone" `
        -Description "Pipeline de build, test, deploy para API + UI. Integración con GitLab." -Labels @("ops", "cicd")

    Add-Issue -ProjectId $projOps -Priority "low" -Name "Monitoreo Centralizado" `
        -Description "Prometheus + Grafana para métricas de todos los servicios." -Labels @("ops", "monitoreo")
}

Write-Host ""
Write-Host "╔═══════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║        ✅ Importación completada exitosamente         ║" -ForegroundColor Green
Write-Host "╚═══════════════════════════════════════════════════════╝" -ForegroundColor Cyan
