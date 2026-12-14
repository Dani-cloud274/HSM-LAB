param(
    [string]$OpenSslPath = (Join-Path $env:ProgramFiles 'Git\usr\bin\openssl.exe')
)

$ErrorActionPreference = 'Stop'
# El fallo esperado se comprueba mediante la salida y el código de OpenSSL.
$PSNativeCommandUseErrorActionPreference = $false

if (-not (Test-Path -LiteralPath $OpenSslPath -PathType Leaf)) {
    throw "No se encontró OpenSSL en '$OpenSslPath'. Indica su ubicación con -OpenSslPath."
}

$clave = Join-Path $PSScriptRoot 'firma-demo-publica.pem'
$firma = Join-Path $PSScriptRoot 'mensaje.sig'
$original = Join-Path $PSScriptRoot 'mensaje.txt'
$modificado = Join-Path $PSScriptRoot 'mensaje-modificado.txt'

foreach ($archivo in @($clave, $firma, $original, $modificado)) {
    if (-not (Test-Path -LiteralPath $archivo -PathType Leaf)) {
        throw "Falta el archivo '$archivo'."
    }
}

$opciones = @('dgst', '-sha256', '-verify', $clave, '-signature', $firma)

Write-Host 'Archivo original'
& $OpenSslPath @opciones $original
if ($LASTEXITCODE -ne 0) {
    throw 'La firma del archivo original debería ser válida.'
}

Write-Host 'Archivo modificado'
# Windows PowerShell puede representar stderr como registros de error.
$ErrorActionPreference = 'Continue'
$resultado = & $OpenSslPath @opciones $modificado 2>$null
$codigo = $LASTEXITCODE
$ErrorActionPreference = 'Stop'

if ($codigo -eq 0 -or $resultado -notcontains 'Verification failure') {
    throw 'No se confirmó el rechazo de la firma del archivo modificado.'
}

Write-Host 'Verification failure (resultado esperado)'
Write-Host 'PRUEBA SUPERADA. Original válido y copia modificada rechazada.' -ForegroundColor Green
