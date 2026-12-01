# =====================================================================
# EjecutarTodo.ps1 - Despliega TiendaG5 con sqlcmd (Windows Authentication)
# Uso (PowerShell, dentro de la carpeta ProyectoFinal):
#     powershell -ExecutionPolicy Bypass -File .\EjecutarTodo.ps1
#     powershell -ExecutionPolicy Bypass -File .\EjecutarTodo.ps1 -Servidor "localhost\SQLEXPRESS"
# No ejecuta los scripts interactivos (restauración, concurrencia, fallo
# del Job, optimización), que se corren a mano en SSMS durante la defensa.
# Antes de Database Mail edite los correos en 06_Automatizacion\01_DatabaseMail.sql
# =====================================================================
param(
    [string]$Servidor = "localhost",
    [switch]$IncluirCorreo
)

$ErrorActionPreference = "Stop"
$raiz = Split-Path -Parent $MyInvocation.MyCommand.Path

$scripts = @(
    "01_Database\01_CrearBaseDatos.sql",
    "01_Database\02_CargaDatos.sql",
    "01_Database\03_Version1_Verificacion.sql",
    "02_Seguridad\01_Logins_Usuarios_Roles.sql",
    "05_ObjetosProgramables\01_Funcion_Vista.sql",
    "05_ObjetosProgramables\02_Procedimientos.sql",
    "05_ObjetosProgramables\03_Triggers.sql",
    "02_Seguridad\02_Permisos_ObjetosProgramables.sql",
    "03_Respaldo\01_Respaldos.sql",
    "04_Interoperabilidad\01_BaseCentral_y_LinkedServer.sql",
    "04_Interoperabilidad\02_Sinonimo.sql"
)
if ($IncluirCorreo) {
    $scripts += "06_Automatizacion\01_DatabaseMail.sql",
                "06_Automatizacion\02_sp_AlertaStockBajo.sql",
                "06_Automatizacion\03_Job_MantenimientoNocturno.sql"
}
$scripts += "09_Documentacion\01_Documentacion_Catalogo.sql"

if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) {
    Write-Host "No se encontró sqlcmd. Instálelo con:  winget install Microsoft.Sqlcmd" -ForegroundColor Red
    exit 1
}

foreach ($s in $scripts) {
    $ruta = Join-Path $raiz $s
    Write-Host "`n=== Ejecutando $s ===" -ForegroundColor Cyan
    & sqlcmd -S $Servidor -E -C -b -f 65001 -i $ruta
    if ($LASTEXITCODE -ne 0) {
        Write-Host "ERROR en $s (código $LASTEXITCODE). Se detiene la ejecución." -ForegroundColor Red
        exit $LASTEXITCODE
    }
}
Write-Host "`nDespliegue completado." -ForegroundColor Green
