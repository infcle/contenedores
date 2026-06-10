<#
.SYNOPSIS
    Módulo PowerShell para interactuar con la API de Plane.
    Maneja autenticación persistente con renovación automática.

.DESCRIPTION
    Proporciona funciones reutilizables para operaciones CRUD en Plane.
    La sesión se guarda en un archivo JSON y se reusa automáticamente.
    Si expira (7 días), se renueva silenciosamente.

.EXAMPLE
    Import-Module ./plane-api.psm1
    Connect-Plane
    Get-PlaneProjects
    Set-PlaneIssue -ProjectId "..." -IssueId "..." -Body @{state="..."}
#>

$Script:SessionFile = Join-Path $PSScriptRoot ".plane-session.json"
$Script:BaseUrl = "http://localhost:8080"
$Script:CredFile = Join-Path $PSScriptRoot ".plane-credentials.json"

# ─── Auth ────────────────────────────────────────────────────────────────────

function Connect-Plane {
    <#
    .SYNOPSIS
        Autentica en Plane y guarda la sesión para reuso.
    .DESCRIPTION
        Si hay una sesión guardada y válida, la reusa.
        Si no, pide credenciales, login, y guarda el session-id.
    #>
    $session = Load-PlaneSession
    if ($session -and (Test-PlaneSession $session)) {
        Write-Verbose "Plane: usando sesión guardada"
        $Script:Session = $session
        return $session
    }

    # Try saved credentials
    $creds = Load-PlaneCredentials
    if (-not $creds) {
        $email = if ($env:PLANE_EMAIL) { $env:PLANE_EMAIL } else { "infcle@gmail.com" }
        $password = $env:PLANE_PASSWORD
        if (-not $password) { throw "PLANE_PASSWORD environment variable is required. Set it in plane/.env or export it." }
        $creds = @{
            email = $email
            password = $password
        }
        Save-PlaneCredentials $creds
    }

    $session = New-PlaneSession $creds.email $creds.password
    if ($session) {
        Save-PlaneSession $session
        $Script:Session = $session
        Write-Host "✅ Plane: autenticado como $($creds.email)" -ForegroundColor Green
    }
    return $session
}

function New-PlaneSession($email, $password) {
    try {
        $csrfResp = Invoke-WebRequest -Uri "$Script:BaseUrl/auth/get-csrf-token/" -UseBasicParsing
        $csrf = ($csrfResp.Content | ConvertFrom-Json).csrf_token
        $loginBody = "email=$email&password=$password"
        $loginHeaders = @{
            "Content-Type" = "application/x-www-form-urlencoded"
            "X-CSRFToken"  = $csrf
            "Cookie"       = "csrftoken=$csrf"
        }
        try {
            $null = Invoke-WebRequest -Uri "$Script:BaseUrl/auth/sign-in/" -Method POST -Body $loginBody `
                -Headers $loginHeaders -UseBasicParsing -MaximumRedirection 0 -SessionVariable s
        } catch {
            # 302 expected — session cookie is in the response
        }
        $ws = Get-Variable -Name s -ValueOnly -ErrorAction SilentlyContinue
        if (-not $ws) { return $null }

        # Extract session-id from cookies
        $cookieJar = $ws.Cookies.GetCookies("$Script:BaseUrl/")
        $sessionId = ($cookieJar | Where-Object { $_.Name -eq "session-id" }).Value
        $csrfToken = ($cookieJar | Where-Object { $_.Name -eq "csrftoken" }).Value

        if (-not $sessionId) { return $null }

        return @{
            sessionId = $sessionId
            csrfToken = $csrfToken
            createdAt = (Get-Date -Format "o")
            expiresAt = ((Get-Date).AddDays(6).ToString("o"))
        }
    } catch {
        Write-Warning "Plane: error de autenticación — $_"
        return $null
    }
}

function Test-PlaneSession($session) {
    if (-not $session) { return $false }
    $expires = [datetime]::Parse($session.expiresAt)
    if ((Get-Date) -gt $expires) { return $false }

    try {
        $headers = Get-PlaneHeaders $session
        $resp = Invoke-WebRequest -Uri "$Script:BaseUrl/api/users/me/" -Headers $headers -UseBasicParsing
        return $resp.StatusCode -eq 200
    } catch {
        return $false
    }
}

# ─── Session Persistence ─────────────────────────────────────────────────────

function Save-PlaneSession($session) {
    $session | ConvertTo-Json | Set-Content -Path $Script:SessionFile -Force
}

function Load-PlaneSession {
    if (Test-Path $Script:SessionFile) {
        try {
            return Get-Content $Script:SessionFile -Raw | ConvertFrom-Json
        } catch { return $null }
    }
    return $null
}

function Save-PlaneCredentials($creds) {
    # Store obfuscated (not plaintext) — base64 encoded
    $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(($creds | ConvertTo-Json)))
    $encoded | Set-Content -Path $Script:CredFile -Force
}

function Load-PlaneCredentials {
    if (Test-Path $Script:CredFile) {
        try {
            $encoded = Get-Content $Script:CredFile -Raw
            $json = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encoded.Trim()))
            return $json | ConvertFrom-Json
        } catch { return $null }
    }
    return $null
}

# ─── Headers ─────────────────────────────────────────────────────────────────

function Get-PlaneHeaders($session) {
    if (-not $session) { $session = $Script:Session }
    return @{
        "Cookie"       = "session-id=$($session.sessionId); csrftoken=$($session.csrfToken)"
        "X-CSRFToken"  = $session.csrfToken
        "Referer"      = "$Script:BaseUrl/"
        "Content-Type" = "application/json"
    }
}

# ─── API Operations ──────────────────────────────────────────────────────────

function Invoke-PlaneApi {
    <#
    .SYNOPSIS
        Ejecuta cualquier llamada a la API de Plane con re-auth automático.
    #>
    param(
        [string]$Method = "GET",
        [string]$Path,
        $Body = $null
    )

    $maxRetries = 2
    for ($i = 0; $i -lt $maxRetries; $i++) {
        $session = $Script:Session
        if (-not $session) { $session = Connect-Plane }
        if (-not $session) { return $null }

        $headers = Get-PlaneHeaders $session
        $params = @{
            Uri         = "$Script:BaseUrl$Path"
            Method      = $Method
            Headers     = $headers
            UseBasicParsing = $true
        }
        if ($Body) {
            $jsonBody = $Body | ConvertTo-Json -Depth 10 -Compress
            $params["Body"] = $jsonBody
        }

        try {
            $resp = Invoke-WebRequest @params
            if ($resp.Content) { return ($resp.Content | ConvertFrom-Json) }
            return $true
        } catch {
            $statusCode = $_.Exception.Response.StatusCode.value__
            if ($statusCode -eq 401 -or $statusCode -eq 403) {
                Write-Verbose "Plane: sesión expirada, re-autenticando..."
                Remove-Item $Script:SessionFile -Force -ErrorAction SilentlyContinue
                $Script:Session = $null
                continue
            }
            # Try to read error body
            try {
                $reader = [System.IO.StreamReader]::new($_.Exception.Response.Content.ReadAsStream())
                $errBody = $reader.ReadToEnd()
                Write-Warning "Plane $Method $Path → $statusCode : $errBody"
                return $null
            } catch {
                Write-Warning "Plane $Method $Path → $statusCode"
                return $null
            }
        }
    }
    Write-Warning "Plane $Method $Path → max retries alcanzado"
    return $null
}

# ─── Convenience Functions ───────────────────────────────────────────────────

function Get-PlaneProjects {
    Invoke-PlaneApi -Path "/api/workspaces/fel-bolivia/projects/"
}

function Get-PlaneProjectIssues($ProjectId) {
    Invoke-PlaneApi -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/issues/"
}

function Get-PlaneProjectStates($ProjectId) {
    Invoke-PlaneApi -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/states/"
}

function Get-PlaneProjectCycles($ProjectId) {
    Invoke-PlaneApi -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/cycles/"
}

function Set-PlaneIssue {
    param($ProjectId, $IssueId, $Body)
    Invoke-PlaneApi -Method PATCH -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/issues/$IssueId/" -Body $Body
}

function Update-PlaneIssueState {
    param($ProjectId, $IssueId, $StateName)
    $states = Get-PlaneProjectStates $ProjectId
    $state = $states | Where-Object { $_.name -eq $StateName }
    if ($state) {
        Set-PlaneIssue -ProjectId $ProjectId -IssueId $IssueId -Body @{state=$state.id}
    } else {
        Write-Warning "Estado '$StateName' no encontrado"
    }
}

function Set-PlaneIssueAssignee {
    param($ProjectId, $IssueId, $UserId)
    Invoke-PlaneApi -Method PATCH -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/issues/$IssueId/" -Body @{assignees=[string[]]@($UserId)}
}

function New-PlanePage {
    <#
    .SYNOPSIS
        Crea una página en Plane con contenido HTML.
    .PARAMETER ProjectId
        UUID del proyecto.
    .PARAMETER Name
        Título de la página.
    .PARAMETER DescriptionHtml
        Contenido en HTML (se envía como description_html).
    .PARAMETER ParentId
        (Opcional) UUID de la página padre para anidamiento.
    #>
    param($ProjectId, $Name, $DescriptionHtml, $ParentId)
    $body = @{
        name = $Name
        description_html = $DescriptionHtml
    }
    if ($ParentId) { $body.parent = $ParentId }
    Invoke-PlaneApi -Method POST -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/pages/" -Body $body
}

function Set-PlanePageDescription {
    <#
    .SYNOPSIS
        Actualiza el contenido HTML de una página existente.
    .PARAMETER ProjectId
        UUID del proyecto.
    .PARAMETER PageId
        UUID de la página.
    .PARAMETER DescriptionHtml
        Nuevo contenido HTML.
    #>
    param($ProjectId, $PageId, $DescriptionHtml)
    Invoke-PlaneApi -Method PATCH -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/pages/$PageId/description/" -Body @{
        description_html = $DescriptionHtml
    }
}

function New-PlanePageBatch {
    <#
    .SYNOPSIS
        Crea múltiples páginas a partir de un array de objetos [{name, html, parentId}].
    #>
    param($ProjectId, $Pages)
    $created = @()
    foreach ($p in $Pages) {
        Write-Host "  → Creando página: $($p.name)..." -ForegroundColor Cyan
        $result = New-PlanePage -ProjectId $ProjectId -Name $p.name -DescriptionHtml $p.html -ParentId $p.parentId
        if ($result) {
            $created += @{name=$p.name; id=$result.id; parentId=$p.parentId}
            Write-Host "    ✅ Creada: $($result.id)" -ForegroundColor Green
        } else {
            Write-Host "    ❌ Falló: $($p.name)" -ForegroundColor Red
        }
    }
    return $created
}

function Add-PlaneIssueToCycle {
    <#
    .SYNOPSIS
        Agrega uno o más issues a un ciclo (sprint).
    .PARAMETER ProjectId
        UUID del proyecto.
    .PARAMETER CycleId
        UUID del ciclo.
    .PARAMETER IssueIds
        Array de UUIDs de issues a agregar.
    #>
    param($ProjectId, $CycleId, [string[]]$IssueIds)
    foreach ($id in $IssueIds) {
        $r = Invoke-PlaneApi -Method POST -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/cycles/$CycleId/cycle-issues/" -Body @{issues=@($id)}
        if (-not $r) { Write-Warning "  Falló al agregar issue $id al ciclo" }
    }
}

function Get-PlaneLabels {
    <#
    .SYNOPSIS
        Obtiene las labels de un proyecto.
    #>
    param($ProjectId)
    Invoke-PlaneApi -Method GET -Path "/api/workspaces/fel-bolivia/projects/$ProjectId/labels/"
}

# ─── Auto-connect on import ──────────────────────────────────────────────────

$Script:Session = $null
Connect-Plane | Out-Null
