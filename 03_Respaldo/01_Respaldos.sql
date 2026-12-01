/* =====================================================================
   Respaldo 01: Respaldos de TiendaG5
   Estrategia (ver EstrategiaRecuperacion.md):
     - Modelo de recuperación FULL
     - Respaldo COMPLETO   : diario (Job de SQL Agent, 11:00 p.m.)
     - Respaldo de LOG     : cada vez que se necesite un punto de restauración
   Carpeta: C:\SQLBackups\TiendaG5\  (la crea el propio SQL Server)
   ===================================================================== */
USE master;
GO

EXEC master.dbo.xp_create_subdir N'C:\SQLBackups\TiendaG5';
GO

/* 1. Respaldo COMPLETO (con CHECKSUM para detectar corrupción) */
BACKUP DATABASE TiendaG5
TO DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_FULL.bak'
WITH INIT, FORMAT, CHECKSUM, COMPRESSION, STATS = 10,
     NAME = N'TiendaG5 - Respaldo completo',
     DESCRIPTION = N'Respaldo completo del Proyecto Final - Grupo 5';
GO
-- NOTA: si su edición no soporta COMPRESSION (Express), quite esa opción.

/* 2. Respaldo del LOG de transacciones */
BACKUP LOG TiendaG5
TO DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_LOG.trn'
WITH INIT, CHECKSUM, STATS = 10,
     NAME = N'TiendaG5 - Respaldo de log';
GO

/* 3. Verificar que los archivos de respaldo sean legibles */
RESTORE VERIFYONLY FROM DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_FULL.bak' WITH CHECKSUM;
RESTORE HEADERONLY FROM DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_FULL.bak';
RESTORE FILELISTONLY FROM DISK = N'C:\SQLBackups\TiendaG5\TiendaG5_FULL.bak';
GO

/* 4. Historial de respaldos registrado en msdb */
SELECT TOP 10
       bs.database_name,
       CASE bs.type WHEN 'D' THEN 'Completo' WHEN 'I' THEN 'Diferencial' WHEN 'L' THEN 'Log' END AS Tipo,
       bs.backup_start_date,
       bs.backup_finish_date,
       CAST(bs.backup_size / 1048576.0 AS DECIMAL(10,2))            AS TamanoMB,
       CAST(bs.compressed_backup_size / 1048576.0 AS DECIMAL(10,2)) AS ComprimidoMB,
       bmf.physical_device_name
FROM msdb.dbo.backupset bs
JOIN msdb.dbo.backupmediafamily bmf ON bmf.media_set_id = bs.media_set_id
WHERE bs.database_name = N'TiendaG5'
ORDER BY bs.backup_finish_date DESC;
GO
