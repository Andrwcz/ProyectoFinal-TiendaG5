/* =====================================================================
   Monitoreo 05: Extended Events
   ---------------------------------------------------------------------
   Alternativa gráfica rápida: SSMS > Management > XEvent Profiler >
   "Standard" (clic derecho > Launch Session) mientras se ejecuta el
   paso 2 de este script.

   Aquí se configura una sesión propia, más útil para el análisis:
     - sql_batch_completed / rpc_completed  -> duración, CPU, lecturas
     - error_reported (severidad >= 11)     -> errores de usuarios
     - lock_timeout_greater_than_0          -> esperas de bloqueos
   Filtrada SOLO a la base TiendaG5. Destino: archivo .xel + ring buffer.
   ===================================================================== */
USE master;
GO

/* ---------- 1. Crear e iniciar la sesión ---------- */
IF EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = N'XE_TiendaG5')
    DROP EVENT SESSION XE_TiendaG5 ON SERVER;
GO

CREATE EVENT SESSION XE_TiendaG5 ON SERVER
ADD EVENT sqlserver.sql_batch_completed (
    ACTION (sqlserver.session_id, sqlserver.username, sqlserver.client_app_name, sqlserver.database_name)
    WHERE sqlserver.database_name = N'TiendaG5'),
ADD EVENT sqlserver.rpc_completed (
    ACTION (sqlserver.session_id, sqlserver.username, sqlserver.client_app_name, sqlserver.database_name)
    WHERE sqlserver.database_name = N'TiendaG5'),
ADD EVENT sqlserver.error_reported (
    ACTION (sqlserver.session_id, sqlserver.username, sqlserver.sql_text, sqlserver.database_name)
    WHERE sqlserver.database_name = N'TiendaG5' AND severity >= 11),
ADD EVENT sqlserver.lock_timeout_greater_than_0 (
    ACTION (sqlserver.session_id, sqlserver.sql_text)
    WHERE sqlserver.database_name = N'TiendaG5')
ADD TARGET package0.event_file (SET filename = N'XE_TiendaG5.xel', max_file_size = 20, max_rollover_files = 2)
WITH (MAX_DISPATCH_LATENCY = 2 SECONDS, STARTUP_STATE = OFF);
GO

ALTER EVENT SESSION XE_TiendaG5 ON SERVER STATE = START;
GO

/* ---------- 2. Actividad CONTROLADA ---------- */
USE TiendaG5;
GO
-- a) Consultas normales
EXEC dbo.sp_ConsultarVentas @FechaInicio = '2026-01-01', @FechaFin = '2026-12-31';
GO
SELECT * FROM dbo.vw_InventarioEstado WHERE EstadoStock = 'Agotado';
GO
-- b) Consulta "pesada" (scan de detalle sin índice adecuado)
SELECT p.Nombre, SUM(dv.Cantidad) AS Unidades
FROM dbo.DetalleVentas dv JOIN dbo.Productos p ON p.ProductoID = dv.ProductoID
WHERE dv.ProductoID BETWEEN 50 AND 60
GROUP BY p.Nombre;
GO
-- c) Errores provocados
BEGIN TRY SELECT 1/0; END TRY BEGIN CATCH PRINT ERROR_MESSAGE(); END CATCH;
GO
BEGIN TRY EXEC dbo.sp_RegistrarVenta 99999, 3, 'Efectivo', N'[{"ProductoID":1,"Cantidad":1}]'; END TRY
BEGIN CATCH PRINT ERROR_MESSAGE(); END CATCH;
GO
-- d) Actividad como otro usuario
EXECUTE AS LOGIN = 'login_analista';
BEGIN TRY UPDATE dbo.Clientes SET Ciudad = N'X' WHERE ClienteID = 1; END TRY BEGIN CATCH PRINT ERROR_MESSAGE(); END CATCH;
REVERT;
GO
WAITFOR DELAY '00:00:04';   -- deja que la sesión escriba al archivo
GO

/* ---------- 3. Captura y análisis ---------- */
USE master;
GO
-- Ruta real del archivo .xel (carpeta LOG de la instancia)
DECLARE @Archivo NVARCHAR(260) =
   (SELECT CAST(t.target_data AS XML).value('(EventFileTarget/File/@name)[1]', 'nvarchar(260)')
    FROM sys.dm_xe_sessions s
    JOIN sys.dm_xe_session_targets t ON t.event_session_address = s.address
    WHERE s.name = N'XE_TiendaG5' AND t.target_name = N'event_file');
DECLARE @Patron NVARCHAR(260) =
    LEFT(@Archivo, LEN(@Archivo) - CHARINDEX('\', REVERSE(@Archivo)) + 1) + N'XE_TiendaG5*.xel';
PRINT 'Leyendo: ' + @Patron;

IF OBJECT_ID('tempdb..#XE') IS NOT NULL DROP TABLE #XE;
SELECT CAST(event_data AS XML) AS x
INTO #XE
FROM sys.fn_xe_file_target_read_file(@Patron, NULL, NULL, NULL);

-- 3.1 Todos los eventos capturados
SELECT x.value('(event/@name)[1]', 'varchar(50)')                                   AS Evento,
       x.value('(event/@timestamp)[1]', 'datetime2')                                 AS FechaUTC,
       x.value('(event/action[@name="session_id"]/value)[1]', 'int')                 AS Sesion,
       x.value('(event/action[@name="username"]/value)[1]', 'nvarchar(128)')         AS Usuario,
       x.value('(event/data[@name="duration"]/value)[1]', 'bigint') / 1000.0         AS Duracion_ms,
       x.value('(event/data[@name="cpu_time"]/value)[1]', 'bigint') / 1000.0         AS CPU_ms,
       x.value('(event/data[@name="logical_reads"]/value)[1]', 'bigint')             AS LecturasLogicas,
       x.value('(event/data[@name="error_number"]/value)[1]', 'int')                 AS Error,
       x.value('(event/data[@name="message"]/value)[1]', 'nvarchar(400)')           AS MensajeError,
       COALESCE(x.value('(event/data[@name="batch_text"]/value)[1]', 'nvarchar(400)'),
                x.value('(event/data[@name="statement"]/value)[1]', 'nvarchar(400)'),
                x.value('(event/action[@name="sql_text"]/value)[1]', 'nvarchar(400)')) AS Texto
FROM #XE
ORDER BY FechaUTC;

-- 3.2 Resumen: ¿qué tipo de eventos y cuánto costaron?
SELECT x.value('(event/@name)[1]', 'varchar(50)') AS Evento,
       COUNT(*)                                    AS Cantidad,
       SUM(x.value('(event/data[@name="logical_reads"]/value)[1]', 'bigint')) AS LecturasTotales,
       MAX(x.value('(event/data[@name="duration"]/value)[1]', 'bigint')) / 1000.0 AS DuracionMax_ms
FROM #XE
GROUP BY x.value('(event/@name)[1]', 'varchar(50)');

-- 3.3 Las 5 sentencias con más lecturas (candidatas a optimizar)
SELECT TOP 5
       x.value('(event/data[@name="logical_reads"]/value)[1]', 'bigint') AS LecturasLogicas,
       x.value('(event/data[@name="duration"]/value)[1]', 'bigint') / 1000.0 AS Duracion_ms,
       COALESCE(x.value('(event/data[@name="batch_text"]/value)[1]', 'nvarchar(400)'),
                x.value('(event/data[@name="statement"]/value)[1]', 'nvarchar(400)')) AS Texto
FROM #XE
WHERE x.value('(event/@name)[1]', 'varchar(50)') IN ('sql_batch_completed','rpc_completed')
ORDER BY LecturasLogicas DESC;
GO

/* ---------- 4. Detener la sesión (se conserva el archivo) ---------- */
ALTER EVENT SESSION XE_TiendaG5 ON SERVER STATE = STOP;
GO
/* INFORMACIÓN OBTENIDA (para explicar en la defensa):
   - Qué sentencias se ejecutaron, quién (usuario/app) y cuándo.
   - Duración, CPU y lecturas lógicas de cada una -> la consulta sobre
     DetalleVentas filtrando por ProductoID es la más costosa (scan):
     candidata para 08_Optimizacion.
   - Errores: división entre cero (8134), cliente inexistente (50001) y
     permiso denegado del analista (229), con el texto que los provocó. */
