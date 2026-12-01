/* =====================================================================
   Respaldo 02: Simulación de pérdida de información y restauración
   ---------------------------------------------------------------------
   Escenario: un usuario ejecuta por error un UPDATE sin WHERE que pone
   todos los clientes en la ciudad "ERROR" y un DELETE que borra todo el
   detalle de compras. Se recupera la base al instante EXACTO anterior
   al error (restauración a un punto en el tiempo con STOPAT).

   IMPORTANTE: ejecutar TODO el script en UNA MISMA ventana de SSMS
   (usa tablas temporales globales ##). Cerrar otras ventanas que estén
   conectadas a TiendaG5.
   ===================================================================== */
USE master;
GO

/* ---------- PASO 1. Respaldo completo de partida ---------- */
BACKUP DATABASE TiendaG5
TO DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_PreIncidente.bak'
WITH INIT, FORMAT, CHECKSUM, NAME = N'TiendaG5 - antes del incidente';
GO

/* ---------- PASO 2. Fotografía del estado correcto ---------- */
IF OBJECT_ID('tempdb..##EstadoCorrecto') IS NOT NULL DROP TABLE ##EstadoCorrecto;
SELECT 'Clientes en Managua' AS Indicador, COUNT(*) AS Valor
INTO ##EstadoCorrecto
FROM TiendaG5.dbo.Clientes WHERE Ciudad = N'Managua'
UNION ALL
SELECT 'Filas DetalleCompras', COUNT(*) FROM TiendaG5.dbo.DetalleCompras
UNION ALL
SELECT 'Clientes con ciudad ERROR', COUNT(*) FROM TiendaG5.dbo.Clientes WHERE Ciudad = N'ERROR';

SELECT * FROM ##EstadoCorrecto;

-- Se guarda el instante previo al incidente
WAITFOR DELAY '00:00:02';
IF OBJECT_ID('tempdb..##Punto') IS NOT NULL DROP TABLE ##Punto;
SELECT GETDATE() AS PuntoRestauracion INTO ##Punto;
WAITFOR DELAY '00:00:02';
GO

/* ---------- PASO 3. INCIDENTE (pérdida / modificación de información) ---------- */
UPDATE TiendaG5.dbo.Clientes SET Ciudad = N'ERROR';          -- ¡sin WHERE!
DELETE FROM TiendaG5.dbo.DetalleCompras;                      -- ¡borrado total!
GO

SELECT 'Clientes en Managua' AS Indicador, COUNT(*) AS Valor FROM TiendaG5.dbo.Clientes WHERE Ciudad = N'Managua'
UNION ALL SELECT 'Filas DetalleCompras', COUNT(*) FROM TiendaG5.dbo.DetalleCompras
UNION ALL SELECT 'Clientes con ciudad ERROR', COUNT(*) FROM TiendaG5.dbo.Clientes WHERE Ciudad = N'ERROR';
GO

/* ---------- PASO 4. Respaldo del final del log (tail-log) ----------
   Captura las transacciones posteriores al último respaldo, incluido
   el error. NORECOVERY deja la base en estado RESTORING. */
ALTER DATABASE TiendaG5 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
BACKUP LOG TiendaG5
TO DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_TailLog.trn'
WITH INIT, NORECOVERY, NAME = N'TiendaG5 - tail log';
GO

/* ---------- PASO 5. Restauración ---------- */
RESTORE DATABASE TiendaG5
FROM DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_PreIncidente.bak'
WITH NORECOVERY, REPLACE;
GO

DECLARE @Stop DATETIME = (SELECT PuntoRestauracion FROM ##Punto);
PRINT CONCAT('Restaurando hasta: ', CONVERT(VARCHAR(30), @Stop, 121));

RESTORE LOG TiendaG5
FROM DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_TailLog.trn'
WITH STOPAT = @Stop, RECOVERY;
GO

ALTER DATABASE TiendaG5 SET MULTI_USER;
GO

/* ---------- PASO 6. Verificación ---------- */
SELECT e.Indicador,
       e.Valor AS ValorAntesDelIncidente,
       r.Valor AS ValorRestaurado,
       CASE WHEN e.Valor = r.Valor THEN 'RECUPERADO OK' ELSE 'REVISAR' END AS Resultado
FROM ##EstadoCorrecto e
JOIN (
    SELECT 'Clientes en Managua' AS Indicador, COUNT(*) AS Valor FROM TiendaG5.dbo.Clientes WHERE Ciudad = N'Managua'
    UNION ALL SELECT 'Filas DetalleCompras', COUNT(*) FROM TiendaG5.dbo.DetalleCompras
    UNION ALL SELECT 'Clientes con ciudad ERROR', COUNT(*) FROM TiendaG5.dbo.Clientes WHERE Ciudad = N'ERROR'
) r ON r.Indicador = e.Indicador;

DBCC CHECKDB (TiendaG5) WITH NO_INFOMSGS;   -- integridad física y lógica
PRINT 'DBCC CHECKDB sin errores.';
GO

/* ---------- PASO 7. Nuevo respaldo completo (inicia nueva cadena) ---------- */
BACKUP DATABASE TiendaG5
TO DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_FULL.bak'
WITH INIT, FORMAT, CHECKSUM, NAME = N'TiendaG5 - completo post-restauración';
GO

/* Historial de restauraciones registrado en msdb */
SELECT TOP 5 destination_database_name, restore_date,
       CASE restore_type WHEN 'D' THEN 'Base' WHEN 'L' THEN 'Log' END AS Tipo, stop_at
FROM msdb.dbo.restorehistory
WHERE destination_database_name = N'TiendaG5'
ORDER BY restore_history_id DESC;
GO
