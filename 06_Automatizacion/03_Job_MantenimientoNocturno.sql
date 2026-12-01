/* =====================================================================
   Automatización 03: Job de SQL Server Agent
   "TiendaG5 - Mantenimiento Nocturno"
   ---------------------------------------------------------------------
   Necesidad real: cada noche la tienda necesita (1) un respaldo,
   (2) mantener índices y estadísticas sanos y (3) saber qué productos
   reabastecer al día siguiente.

     STEP 1  Respaldo completo + verificación
     STEP 2  Mantenimiento de índices (REORGANIZE/REBUILD) y estadísticas
     STEP 3  Alerta de stock bajo por correo (Database Mail)
     SCHEDULE  Diario 11:00 p.m.
     Notificación por correo al OperadorDBA si el Job FALLA.

   Requisito: el servicio "SQL Server Agent" debe estar INICIADO
   (SSMS > SQL Server Agent > clic derecho > Start).
   ===================================================================== */
USE msdb;
GO

DECLARE @Job NVARCHAR(128) = N'TiendaG5 - Mantenimiento Nocturno';

IF EXISTS (SELECT 1 FROM dbo.sysjobs WHERE name = @Job)
    EXEC dbo.sp_delete_job @job_name = @Job, @delete_unused_schedule = 1;

/* ---------- JOB ---------- */
EXEC dbo.sp_add_job
     @job_name                    = @Job,
     @description                 = N'Respaldo, mantenimiento de índices/estadísticas y alerta de inventario de TiendaG5.',
     @category_name               = N'Database Maintenance',
     @owner_login_name            = N'sa',
     @enabled                     = 1,
     @notify_level_eventlog       = 2,          -- registrar en Visor de eventos si falla
     @notify_level_email          = 2,          -- 2 = enviar correo cuando FALLA
     @notify_email_operator_name  = N'OperadorDBA';

/* ---------- STEP 1: Respaldo ---------- */
EXEC dbo.sp_add_jobstep
     @job_name          = @Job,
     @step_id           = 1,
     @step_name         = N'1 - Respaldo completo',
     @subsystem         = N'TSQL',
     @database_name     = N'master',
     @command           = N'
EXEC master.dbo.xp_create_subdir N''C:\SQLBackups\TiendaG5'';
DECLARE @Archivo NVARCHAR(260) =
    N''C:\SQLBackups\TiendaG5\TiendaG5_JOB_'' + FORMAT(GETDATE(), ''yyyyMMdd_HHmm'') + N''.bak'';
BACKUP DATABASE TiendaG5 TO DISK = @Archivo WITH INIT, CHECKSUM, NAME = N''TiendaG5 - Job nocturno'';
RESTORE VERIFYONLY FROM DISK = @Archivo WITH CHECKSUM;
PRINT ''Respaldo generado y verificado: '' + @Archivo;',
     @on_success_action = 3,   -- ir al siguiente paso
     @on_fail_action    = 2,   -- terminar reportando FALLO
     @retry_attempts    = 1,
     @retry_interval    = 1;

/* ---------- STEP 2: Mantenimiento de índices y estadísticas ---------- */
EXEC dbo.sp_add_jobstep
     @job_name          = @Job,
     @step_id           = 2,
     @step_name         = N'2 - Indices y estadisticas',
     @subsystem         = N'TSQL',
     @database_name     = N'TiendaG5',
     @command           = N'
SET NOCOUNT ON;
DECLARE @sql NVARCHAR(MAX) = N'''';
-- Regla estándar: 5%-30% fragmentación = REORGANIZE ; >30% = REBUILD (solo índices con > 8 páginas)
SELECT @sql += CASE WHEN ips.avg_fragmentation_in_percent > 30
                    THEN N''ALTER INDEX '' + QUOTENAME(i.name) + N'' ON dbo.'' + QUOTENAME(t.name) + N'' REBUILD;''
                    ELSE N''ALTER INDEX '' + QUOTENAME(i.name) + N'' ON dbo.'' + QUOTENAME(t.name) + N'' REORGANIZE;''
               END + CHAR(10)
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, ''LIMITED'') ips
JOIN sys.indexes i ON i.object_id = ips.object_id AND i.index_id = ips.index_id
JOIN sys.tables  t ON t.object_id = i.object_id
WHERE ips.avg_fragmentation_in_percent >= 5 AND ips.page_count > 8 AND i.name IS NOT NULL;
PRINT ISNULL(NULLIF(@sql, N''''), N''Sin índices fragmentados.'');
EXEC sys.sp_executesql @sql;
EXEC sys.sp_updatestats;
SELECT COUNT(*) AS ProductosRevisados FROM dbo.Productos;',
     @on_success_action = 3,
     @on_fail_action    = 2;

/* ---------- STEP 3: Alerta de stock por correo ---------- */
EXEC dbo.sp_add_jobstep
     @job_name          = @Job,
     @step_id           = 3,
     @step_name         = N'3 - Alerta de stock bajo',
     @subsystem         = N'TSQL',
     @database_name     = N'TiendaG5',
     @command           = N'EXEC dbo.sp_AlertaStockBajo;',
     @on_success_action = 1,   -- terminar con ÉXITO
     @on_fail_action    = 2;

EXEC dbo.sp_update_job @job_name = @Job, @start_step_id = 1;

/* ---------- SCHEDULE: diario a las 11:00 p.m. ---------- */
EXEC dbo.sp_add_jobschedule
     @job_name               = @Job,
     @name                   = N'Diario 23:00',
     @enabled                = 1,
     @freq_type              = 4,        -- diario
     @freq_interval          = 1,        -- cada 1 día
     @freq_subday_type       = 1,        -- a una hora específica
     @active_start_time      = 230000;   -- HHMMSS

/* Asignar al servidor local */
EXEC dbo.sp_add_jobserver @job_name = @Job, @server_name = N'(local)';
GO

/* =====================================================================
   EJECUCIÓN MANUAL (para la defensa)
   ===================================================================== */
EXEC msdb.dbo.sp_start_job @job_name = N'TiendaG5 - Mantenimiento Nocturno';
GO
WAITFOR DELAY '00:00:20';   -- el Job corre en segundo plano
GO

/* =====================================================================
   EJECUCIÓN PROGRAMADA (demostración rápida): agrega un horario único
   dentro de 2 minutos para ver la ejecución automática sin esperar a la
   noche. Luego se revisa el historial.
   ===================================================================== */
DECLARE @Hora INT = CAST(FORMAT(DATEADD(MINUTE, 2, GETDATE()), 'HHmmss') AS INT);
DECLARE @Fecha INT = CAST(FORMAT(GETDATE(), 'yyyyMMdd') AS INT);
IF EXISTS (SELECT 1 FROM msdb.dbo.sysschedules WHERE name = N'Demo - una vez')
    EXEC msdb.dbo.sp_delete_schedule @schedule_name = N'Demo - una vez', @force_delete = 1;
EXEC msdb.dbo.sp_add_jobschedule
     @job_name          = N'TiendaG5 - Mantenimiento Nocturno',
     @name              = N'Demo - una vez',
     @freq_type         = 1,          -- una sola vez
     @active_start_date = @Fecha,
     @active_start_time = @Hora;
PRINT CONCAT('Ejecución programada a las ', FORMAT(DATEADD(MINUTE, 2, GETDATE()), 'HH:mm:ss'));
GO

/* =====================================================================
   REVISIÓN DE HISTORIAL (también: SQL Server Agent > Jobs >
   clic derecho > View History)
   ===================================================================== */
SELECT j.name                                         AS Job,
       h.step_id                                      AS Paso,
       h.step_name                                    AS NombrePaso,
       msdb.dbo.agent_datetime(h.run_date, h.run_time) AS FechaHora,
       CASE h.run_status WHEN 0 THEN 'FALLÓ' WHEN 1 THEN 'ÉXITO' WHEN 2 THEN 'Reintento'
                         WHEN 3 THEN 'Cancelado' WHEN 4 THEN 'En curso' END AS Estado,
       STUFF(STUFF(RIGHT(CONCAT('000000', h.run_duration), 6), 5, 0, ':'), 3, 0, ':') AS Duracion,
       h.message                                      AS Mensaje
FROM msdb.dbo.sysjobhistory h
JOIN msdb.dbo.sysjobs j ON j.job_id = h.job_id
WHERE j.name = N'TiendaG5 - Mantenimiento Nocturno'
ORDER BY h.instance_id DESC;

-- Horarios y próxima ejecución
SELECT s.name AS Horario, js.next_run_date, js.next_run_time
FROM msdb.dbo.sysjobschedules js
JOIN msdb.dbo.sysschedules s ON s.schedule_id = js.schedule_id
JOIN msdb.dbo.sysjobs j      ON j.job_id = js.job_id
WHERE j.name = N'TiendaG5 - Mantenimiento Nocturno';
GO
