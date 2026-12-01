/* =====================================================================
   Automatización 04: Diagnóstico de fallo en el Job
   ---------------------------------------------------------------------
   1. Se provoca un ERROR CONTROLADO en el STEP 2: se cambia su comando
      para que consulte una tabla que no existe (dbo.ProductosRespaldo),
      simulando un script que quedó desactualizado tras un cambio.
   2. Se ejecuta el Job -> falla -> el Agent envía correo al OperadorDBA
      (Database Mail integrado con el proceso: "Job fallido").
   3. Con Job History se identifica: Step afectado, fecha/hora,
      mensaje de error y causa.
   4. Se corrige el Step y se demuestra una ejecución exitosa.
   ===================================================================== */
USE msdb;
GO

/* ---------- 1. Error controlado ---------- */
EXEC dbo.sp_update_jobstep
     @job_name = N'TiendaG5 - Mantenimiento Nocturno',
     @step_id  = 2,
     @command  = N'SET NOCOUNT ON;
EXEC sys.sp_updatestats;
SELECT COUNT(*) AS ProductosRevisados FROM dbo.ProductosRespaldo;   -- ERROR: la tabla no existe';
GO

/* ---------- 2. Ejecutar y esperar ---------- */
EXEC dbo.sp_start_job @job_name = N'TiendaG5 - Mantenimiento Nocturno';
GO
WAITFOR DELAY '00:00:25';
GO

/* ---------- 3. Diagnóstico con Job History ---------- */
-- Última ejecución, paso por paso
SELECT TOP 10
       h.instance_id,
       h.step_id                                       AS Paso,
       h.step_name                                     AS StepAfectado,
       msdb.dbo.agent_datetime(h.run_date, h.run_time) AS FechaHora,
       CASE h.run_status WHEN 0 THEN 'FALLÓ' WHEN 1 THEN 'ÉXITO' WHEN 2 THEN 'Reintento'
                         WHEN 3 THEN 'Cancelado' END   AS Estado,
       h.sql_message_id                                AS NumeroError,
       h.sql_severity                                  AS Severidad,
       h.message                                       AS MensajeError
FROM dbo.sysjobhistory h
JOIN dbo.sysjobs j ON j.job_id = h.job_id
WHERE j.name = N'TiendaG5 - Mantenimiento Nocturno'
ORDER BY h.instance_id DESC;

-- Solo el paso que falló (la respuesta directa para la defensa)
SELECT TOP 1
       h.step_id, h.step_name,
       msdb.dbo.agent_datetime(h.run_date, h.run_time) AS FechaHora,
       h.sql_message_id, h.message
FROM dbo.sysjobhistory h
JOIN dbo.sysjobs j ON j.job_id = h.job_id
WHERE j.name = N'TiendaG5 - Mantenimiento Nocturno'
  AND h.step_id > 0 AND h.run_status = 0
ORDER BY h.instance_id DESC;
/* Resultado esperado:
   Step afectado : 2 - Indices y estadisticas
   Error         : 208  "Invalid object name 'dbo.ProductosRespaldo'."
   CAUSA         : el comando del paso referencia un objeto inexistente;
                   el paso 3 NO se ejecutó porque @on_fail_action = 2
                   (terminar reportando fallo).                         */

-- ¿Se envió la notificación de fallo por correo?
SELECT TOP 5 mailitem_id, recipients, subject, sent_status, send_request_date
FROM dbo.sysmail_allitems
ORDER BY mailitem_id DESC;
GO

/* ---------- 4. Corrección: restaurar el comando correcto del Step 2 ---------- */
EXEC dbo.sp_update_jobstep
     @job_name = N'TiendaG5 - Mantenimiento Nocturno',
     @step_id  = 2,
     @command  = N'
SET NOCOUNT ON;
DECLARE @sql NVARCHAR(MAX) = N'''';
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
SELECT COUNT(*) AS ProductosRevisados FROM dbo.Productos;';
GO

EXEC dbo.sp_start_job @job_name = N'TiendaG5 - Mantenimiento Nocturno';
GO
WAITFOR DELAY '00:00:25';
GO

-- Debe verse ÉXITO en los 3 pasos y en el resumen (step_id = 0)
SELECT TOP 4
       h.step_id, h.step_name,
       msdb.dbo.agent_datetime(h.run_date, h.run_time) AS FechaHora,
       CASE h.run_status WHEN 0 THEN 'FALLÓ' WHEN 1 THEN 'ÉXITO' END AS Estado,
       h.message
FROM dbo.sysjobhistory h
JOIN dbo.sysjobs j ON j.job_id = h.job_id
WHERE j.name = N'TiendaG5 - Mantenimiento Nocturno'
ORDER BY h.instance_id DESC;
GO
