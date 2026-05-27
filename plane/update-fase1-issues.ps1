<#
.SYNOPSIS
    Actualiza los issues de Fase 1 (Core Facturación) con:
    - Descripciones detalladas + acceptance criteria
    - Asignación al ciclo Fase 1
    - Estado → Todo
#>

$ErrorActionPreference = "Stop"
$ModulePath = Join-Path $PSScriptRoot "plane-api.psm1"
Import-Module $ModulePath -Force

$apiProject = "d4e2c546-5b03-46de-b26a-e77c969bdff9"
$fase1Cycle = "104ce68d-2196-4343-9154-dc72d2c20498"
$todoState = "e9edd9c1-e2b3-4a3d-821c-3eb8b33070da"

$issueIds = @()

function Update-Issue($id, $name, $stateId, $descHtml) {
    Write-Host "`n📝 $name..." -ForegroundColor Cyan
    $body = @{
        description_html = $descHtml
        state_id = $stateId
    }
    $result = Set-PlaneIssue -ProjectId $apiProject -IssueId $id -Body $body
    if ($result) {
        Write-Host "   ✅ Actualizado" -ForegroundColor Green
        $script:issueIds += $id
    } else {
        Write-Host "   ❌ Falló" -ForegroundColor Red
    }
}

# ─── 1. Cliente SOAP SIAT ─────────────────────────────────────────────────────

Update-Issue -id "d221f457-d612-411c-be2f-4ed30d0932b6" -name "Cliente SOAP SIAT" -stateId $todoState -descHtml @"
<h3>Descripción</h3>
<p>Implementar el cliente SOAP en Java para consumir los servicios web del SIN (Servicio de Impuestos Nacionales de Bolivia). Este cliente es la base de toda la comunicación con el SIAT y debe manejar autenticación, encriptación, reintentos y logging.</p>

<h3>Requerimientos</h3>
<ul>
  <li>Generar el WSDL client a partir de los WSDL oficiales del SIN (modalidad Proveedor)</li>
  <li>Soportar todos los servicios definidos en <code>https://siatinfo.impuestos.gob.bo/index.php/facturacion-en-linea/implementacion-servicios-facturacion/facturacion-electronica/recepcion-factura-electronica</code></li>
  <li>Manejo de <code>cuis</code>, <code>cufd</code> y <code>token</code> delegado en cada request</li>
  <li>Pool de conexiones con timeout configurable</li>
  <li>Logging de cada request/response SOAP (para auditoría)</li>
  <li>Manejo de errores SOAP (SOAPFault) y transformación a excepciones del dominio</li>
</ul>

<h3>Criterios de Aceptación</h3>
<ol>
  <li><strong>CA-01</strong>: El cliente puede autenticarse correctamente usando CUIS + CUFD + token delegado</li>
  <li><strong>CA-02</strong>: Las llamadas SOAP incluyen los headers de seguridad requeridos (token delegado cifrado)</li>
  <li><strong>CA-03</strong>: Timeout de conexión y lectura configurables por property</li>
  <li><strong>CA-04</strong>: Los errores SOAP se mapean a excepciones del dominio (p.ej. <code>SiatConnectionException</code>, <code>SiatAuthException</code>, <code>SiatBusinessException</code>)</li>
  <li><strong>CA-05</strong>: Log estructurado de cada request/response con nivel DEBUG, sanitizando datos sensibles</li>
  <li><strong>CA-06</strong>: Pool de conexiones HTTP con máximo de 10 conexiones simultáneas</li>
  <li><strong>CA-07</strong>: Soporte para reintento automático en errores de red (hasta 3 intentos con backoff exponencial)</li>
</ol>
"@

# ─── 2. Algoritmo CUF (Módulo 11) ──────────────────────────────────────────────

Update-Issue -id "c2668d42-eea6-42ad-81f0-778a369dd2a3" -name "Algoritmo CUF (Módulo 11)" -stateId $todoState -descHtml @"
<h3>Descripción</h3>
<p>Implementar el Algoritmo CUF (Código Único de Facturación) basado en el Módulo 11 del SIN. Es un algoritmo de control que genera un código de 13 caracteres alfanuméricos a partir de los datos de la factura. Es <strong>independiente</strong> del resto del sistema y puede implementarse como utilidad pura.</p>

<p>Referencia oficial: <a href="https://siatinfo.impuestos.gob.bo/index.php/facturacion-en-linea/algoritmos-utilizados/algoritmo-modulo-11">Algoritmo Módulo 11 - SIAT</a></p>

<h3>Requerimientos</h3>
<ul>
  <li>Input: NIT (13 dígitos), CUFD (17 dígitos), tipoEmision (1 dígito), tipoDocumentoFiscal (2 dígitos), númeroFactura (10 dígitos), sucursal (4 dígitos), puntoVenta (4 dígitos)</li>
  <li>Output: Código CUF de 13 caracteres alfanuméricos</li>
  <li>Cálculo del dígito verificador usando Módulo 11 con factores de peso</li>
  <li>Validación de dígito verificador (dado un CUF, verificar que sea válido)</li>
  <li>Serializer para formatear número de factura a 10 dígitos con leading zeros</li>
</ul>

<h3>Criterios de Aceptación</h3>
<ol>
  <li><strong>CA-01</strong>: El CUF generado tiene exactamente 13 caracteres alfanuméricos</li>
  <li><strong>CA-02</strong>: Dado el mismo input, produce el mismo CUF (determinístico)</li>
  <li><strong>CA-03</strong>: El dígito verificador calculado es correcto según la especificación del SIN</li>
  <li><strong>CA-04</strong>: El método de validación <code>esCufValido(cuf)</code> retorna true/false correctamente</li>
  <li><strong>CA-05</strong>: Maneja correctamente números de factura con diferentes longitudes (hasta 10 dígitos)</li>
  <li><strong>CA-06</strong>: Cobertura de tests ≥ 90% en el algoritmo</li>
  <li><strong>CA-07</strong>: Implementado como clase utility stateless (sin dependencias de Spring/DB)</li>
</ol>
"@

# ─── 3. Firma Digital XML ─────────────────────────────────────────────────────

Update-Issue -id "670654a0-7301-4f06-a3fb-d62f22f4264e" -name "Firma Digital XML" -stateId $todoState -descHtml @"
<h3>Descripción</h3>
<p>Implementar el proceso de firma digital XML para facturas electrónicas según la especificación del SIN. Debe soportar XAdES (XML Advanced Electronic Signatures), canonicalización XML, hash SHA256 y firma RSA con certificado digital.</p>

<p>Referencia oficial: <a href="https://siatinfo.impuestos.gob.bo/index.php/facturacion-en-linea/firma-digital/firma-digital">Firma Digital - SIAT</a></p>

<h3>Requerimientos</h3>
<ul>
  <li>Integración con la entidad <code>DigitalCertificate</code> existente (carga del certificado .p12/.pfx)</li>
  <li>Implementar el pipeline: XML generado → canonicalización (C14N Exclusive) → hash SHA256 → firma RSA → envoltura XAdES</li>
  <li>Soporte para certificados emitidos por la autoridad certificadora del SIN (o cualquier CA X.509)</li>
  <li>Validación de la firma generada (auto-verificación antes de enviar)</li>
  <li>Manejo de errores: certificado expirado, contraseña incorrecta, XML malformado</li>
</ul>

<h3>Criterios de Aceptación</h3>
<ol>
  <li><strong>CA-01</strong>: La firma se genera en formato XAdES-EPES (antes XAdES-BES) según especificación SIN</li>
  <li><strong>CA-02</strong>: El XML firmado pasa la validación contra el schema XSD oficial del SIN</li>
  <li><strong>CA-03</strong>: La canonicalización usa Exclusive XML Canonicalization (C14N Exclusive) sin comentarios</li>
  <li><strong>CA-04</strong>: El hash es SHA256 sobre el contenido canonicalizado</li>
  <li><strong>CA-05</strong>: La firma puede ser verificada con la clave pública del certificado</li>
  <li><strong>CA-06</strong>: Certificado expirado → lanza <code>CertificateExpiredException</code></li>
  <li><strong>CA-07</strong>: Contraseña incorrecta → lanza <code>CertificateDecryptionException</code></li>
  <li><strong>CA-08</strong>: Rendimiento: firma completa en &lt; 2 segundos</li>
</ol>
"@

# ─── 4. Flujo de Emisión ─────────────────────────────────────────────────────

Update-Issue -id "bbbce0b1-7827-4edc-a763-d65825df5d41" -name "Flujo de Emisión" -stateId $todoState -descHtml @"
<h3>Descripción</h3>
<p>Implementar el flujo completo de emisión de factura electrónica. Este es el core del sistema: orquestar la generación de XML, cálculo de CUF, firma digital y envío al SIN a través del cliente SOAP.</p>

<h3>Requerimientos</h3>
<ul>
  <li>Pipeline completo: <code>Invoice → XML Generator → CUF Calculator → Digital Signer → SOAP Sender</code></li>
  <li>Generación de XML de factura por sector documental (según tipo de factura)</li>
  <li>Validación pre-emisión: datos obligatorios, CUIS/CUFD vigentes, certificado válido</li>
  <li>Registro del resultado de emisión en la entidad <code>Invoice</code> (SIN aceptación/rechazo, código de control, número de factura)</li>
  <li>Manejo de estados intermedios: Emitida, Rechazada, Pendiente de Envío</li>
  <li>Notificación SSE del resultado al frontend</li>
  <li>Retry automático ante errores de comunicación (máximo 3 intentos)</li>
</ul>

<h3>Criterios de Aceptación</h3>
<ol>
  <li><strong>CA-01</strong>: El pipeline completo se ejecuta en &lt; 10 segundos para una factura individual</li>
  <li><strong>CA-02</strong>: La factura generada en XML pasa validación contra XSD oficial del SIN</li>
  <li><strong>CA-03</strong>: El CUF se calcula y se inserta en el XML antes de la firma</li>
  <li><strong>CA-04</strong>: La firma digital se aplica sobre el XML completo con CUF incluido</li>
  <li><strong>CA-05</strong>: El SOAP request se envía al endpoint correcto según ambiente (producción/certificación)</li>
  <li><strong>CA-06</strong>: Si el SIN rechaza la factura, se registra el error y la factura queda en estado <code>Rechazada</code> con el mensaje del SIN</li>
  <li><strong>CA-07</strong>: Si el SIN acepta, se guarda el CUF, número de factura asignado y estado <code>Emitida</code></li>
  <li><strong>CA-08</strong>: Se emite evento SSE al frontend con el resultado de la emisión</li>
  <li><strong>CA-09</strong>: Timeout de envío SOAP configurable (default 30s)</li>
</ol>
"@

# ─── Agregar al ciclo Fase 1 ──────────────────────────────────────────────────
Write-Host "`n📌 Agregando issues al ciclo..." -ForegroundColor Yellow
Add-PlaneIssueToCycle -ProjectId $apiProject -CycleId $fase1Cycle -IssueIds $issueIds

Write-Host "`n🎉 Fase 1 actualizada!" -ForegroundColor Green
Write-Host "   Issues movidos a Todo y asignados al ciclo Fase 1 - Core Facturación" -ForegroundColor Cyan
Write-Host "   Ver en: http://localhost:8080/fel-bolivia/project/$apiProject/cycles/104ce68d-2196-4343-9154-dc72d2c20498" -ForegroundColor Cyan
