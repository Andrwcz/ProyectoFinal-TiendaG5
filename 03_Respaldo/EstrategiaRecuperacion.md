# Estrategia básica de respaldo y recuperación — TiendaG5

## Objetivos
| Indicador | Meta | Justificación |
|---|---|---|
| RPO (pérdida máxima aceptable) | 1 hora | Una tienda puede re-digitar como máximo una hora de facturas. |
| RTO (tiempo máximo de recuperación) | 30 minutos | La base pesa pocos MB; restaurar toma segundos. |

## Configuración
- **Modelo de recuperación:** `FULL` → permite respaldos de log y restaurar a un instante exacto (`STOPAT`).
- **Ubicación:** `C:\SQLBackups\TiendaG5\` (en producción: otro disco + copia fuera del servidor).
- **Opciones:** `CHECKSUM` (detecta corrupción) y `COMPRESSION` (menos espacio).

## Plan de respaldos
| Tipo | Frecuencia | Cómo |
|---|---|---|
| Completo | Diario, 11:00 p.m. | Paso 1 del Job `TiendaG5 - Mantenimiento Nocturno` |
| Log de transacciones | Cada hora (recomendado) | `BACKUP LOG` (script `01_Respaldos.sql`) |
| Verificación | Después de cada completo | `RESTORE VERIFYONLY ... WITH CHECKSUM` |

## Procedimiento de recuperación ante error humano (UPDATE/DELETE sin WHERE)
1. Anotar la hora aproximada del error.
2. Poner la base en `SINGLE_USER` para detener nuevas transacciones.
3. Respaldar el final del log (*tail-log*) con `NORECOVERY`.
4. Restaurar el último respaldo completo con `NORECOVERY`.
5. Restaurar los logs en orden; el último con `STOPAT = <hora previa al error>` y `RECOVERY`.
6. Volver a `MULTI_USER`, verificar datos y ejecutar `DBCC CHECKDB`.
7. Tomar un respaldo completo nuevo.

Demostración completa: `02_Simulacion_Perdida_y_Restauracion.sql`.

## Procedimiento ante pérdida total del servidor
1. Instalar SQL Server en el equipo nuevo.
2. Copiar los `.bak` y `.trn` desde la copia externa.
3. `RESTORE DATABASE ... WITH MOVE` (si cambian las rutas) + logs.
4. Recrear logins (`02_Seguridad/01_Logins_Usuarios_Roles.sql`) y reasignar usuarios huérfanos con `ALTER USER usr_x WITH LOGIN = login_x`.
5. Recrear Jobs y Database Mail (carpeta `06_Automatizacion`).
