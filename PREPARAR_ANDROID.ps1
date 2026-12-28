$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$flutter = 'flutter'
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    foreach ($candidate in @('C:\src\flutter\bin\flutter.bat', "$HOME\Documents\flutter\bin\flutter.bat")) {
        if (Test-Path $candidate) { $flutter = $candidate; break }
    }
}
function EjecutarFlutter([string[]]$argus) {
    & $flutter @argus
    if ($LASTEXITCODE -ne 0) { throw "Fallo flutter $($argus -join ' ')" }
}
Write-Host '[1/5] Comprobando Flutter...' -ForegroundColor Cyan
EjecutarFlutter @('--version')

Write-Host '[2/5] Verificando plataforma Android y recursos...' -ForegroundColor Cyan
if (-not (Test-Path 'android/app/build.gradle.kts')) { throw 'Extrae todo el ZIP, incluyendo la carpeta android.' }
if (-not (Test-Path 'assets/roads/cusco.json')) { throw 'No se encontro el catalogo de rutas.' }
Write-Host '[3/5] Configuracion de Android incluida. Se mantienen los archivos del proyecto.' -ForegroundColor Cyan

Write-Host '[4/5] Instalando dependencias Flutter...' -ForegroundColor Cyan
EjecutarFlutter @('pub','get')
Write-Host '[5/5] Ejecutando pruebas...' -ForegroundColor Cyan
EjecutarFlutter @('test')
Write-Host 'Preparacion finalizada. Para instalar en el celular ejecuta: flutter devices; flutter run --dart-define-from-file=config/local.json -d ID_DEL_DISPOSITIVO' -ForegroundColor Green
Write-Host 'No es necesario ejecutar SQL ni restablecer contrasenas.' -ForegroundColor Yellow
