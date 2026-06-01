$token = $env:GITHUB_TOKEN
if (-not $token) { throw "GITHUB_TOKEN environment variable is required" }
if (-not $env:BRIDGE_SHARED_SECRET) { throw "BRIDGE_SHARED_SECRET environment variable is required" }
$planeSession = Get-Content ".plane-session.json" -Raw | ConvertFrom-Json
$planeHeaders = @{
  "Cookie" = "session-id=$($planeSession.sessionId)"
  "Content-Type" = "application/json"
  "X-CSRFToken" = $planeSession.csrfToken
}
$githubHeaders = @{
  "Authorization" = "Bearer $token"
  "Accept" = "application/vnd.github+json"
  "Content-Type" = "application/json"
}

# Configuración del mapeo
$projectMap = @{
    "d4e2c546-5b03-46de-b26a-e77c969bdff9" = "KernoTec/kbi_billing_api"
    "b7a5488a-0492-482f-b378-797ac27b88c8" = "KernoTec/kbi_billing_ui"
    "02380e15-78eb-4845-9cef-86a55ffdbfb3" = "KernoTec/kbi_billing_doc"
    "48af34cf-7559-4f3d-8393-766fe236eeeb" = "KernoTec/kbi_billing_doc"
}

# Obtener todos los proyectos
$projs = Invoke-WebRequest -Uri "http://172.21.11.56:8080/api/workspaces/fel-bolivia/projects/" -Method GET -Headers $planeHeaders -SkipCertificateCheck
$projsData = $projs.Content | ConvertFrom-Json

foreach ($proj in $projsData) {
    if (-not $projectMap.ContainsKey($proj.id)) { continue }
    
    $repo = $projectMap[$proj.id]
    Write-Host "--- Procesando $($proj.name) → $repo ---"

    # Obtener issues del proyecto
    $ir = Invoke-WebRequest -Uri "http://172.21.11.56:8080/api/workspaces/fel-bolivia/projects/$($proj.id)/issues/" -Method GET -Headers $planeHeaders -SkipCertificateCheck
    $issues = ($ir.Content | ConvertFrom-Json).results

    foreach ($issue in $issues) {
        Write-Host "  Sync: $($issue.name)"
        
        # 1. Crear en GitHub
        $ghBody = @{
            title = "$($issue.name)"
            body = "> Sincronizado desde Plane: $($issue.sequence_id)`n`n$($issue.description_html -replace '<[^>]*>', '')"
        } | ConvertTo-Json

        try {
            $ghResp = Invoke-WebRequest -Uri "https://api.github.com/repos/$repo/issues" -Method POST -Headers $githubHeaders -Body $ghBody -SkipCertificateCheck
            $ghIssue = $ghResp.Content | ConvertFrom-Json
            Write-Host "    ✅ GitHub issue #$($ghIssue.number) creado"

            # 2. Registrar en bridge
            $bridgeBody = @{
                planeProjectId = $proj.id
                planeIssueId = $issue.id
                githubRepo = $repo
                githubIssueNumber = $ghIssue.number
            } | ConvertTo-Json
            Invoke-WebRequest -Uri "http://127.0.0.1:3000/backfill/status?token=$env:BRIDGE_SHARED_SECRET" -Method POST -Body $bridgeBody -Headers @{"Content-Type"="application/json"} -SkipCertificateCheck | Out-Null
            Write-Host "    ✅ Mapeo registrado en bridge"
        } catch {
            Write-Host "    ❌ Error: $($_.Exception.Message)"
        }
    }
}
Write-Host "✅ Backfill finalizado"
