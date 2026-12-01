/* =====================================================================
   Monitoreo 01: Observación y línea base (comportamiento NORMAL)
   ---------------------------------------------------------------------
   Ejecutar antes de optimizar. Guardar capturas/resultados en
   09_Documentacion/Evidencias para comparar con la Versión 2.0.
   Las secciones se pueden ejecutar por separado.
   ===================================================================== */
USE master;
GO

/* ---------- 1. SESIONES ACTIVAS (usuarios conectados) ---------- */
SELECT s.session_id, s.login_name, s.host_name, s.program_name,
       DB_NAME(s.database_id) AS BaseDatos, s.status,
       s.cpu_time AS CPU_ms, s.reads, s.writes, s.logical_reads,
       s.login_time, s.last_request_end_time
FROM sys.dm_exec_sessions s
WHERE s.is_user_process = 1
ORDER BY s.cpu_time DESC;

/* ---------- 2. SOLICITUDES EN EJECUCIÓN (qué se está ejecutando ahora) ---------- */
SELECT r.session_id, r.status, r.command,
       DB_NAME(r.database_id)        AS BaseDatos,
       r.wait_type, r.wait_time, r.blocking_session_id,
       r.cpu_time, r.total_elapsed_time AS Duracion_ms, r.logical_reads,
       SUBSTRING(t.text, (r.statement_start_offset / 2) + 1,
                 ((CASE r.statement_end_offset WHEN -1 THEN DATALENGTH(t.text)
                   ELSE r.statement_end_offset END - r.statement_start_offset) / 2) + 1) AS SentenciaActual
FROM sys.dm_exec_requests r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE r.session_id <> @@SPID AND r.session_id > 50;

/* ---------- 3. DURACIÓN DE CONSULTAS (top 10 por tiempo promedio en TiendaG5) ---------- */
SELECT TOP 10
       qs.execution_count                                         AS Ejecuciones,
       CAST(qs.total_elapsed_time / 1000.0 / qs.execution_count AS DECIMAL(12,2)) AS DuracionProm_ms,
       CAST(qs.total_worker_time  / 1000.0 / qs.execution_count AS DECIMAL(12,2)) AS CPUProm_ms,
       qs.total_logical_reads / qs.execution_count                AS LecturasProm,
       qs.last_execution_time,
       SUBSTRING(st.text, (qs.statement_start_offset / 2) + 1,
                 ((CASE qs.statement_end_offset WHEN -1 THEN DATALENGTH(st.text)
                   ELSE qs.statement_end_offset END - qs.statement_start_offset) / 2) + 1) AS Consulta
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
WHERE st.dbid = DB_ID(N'TiendaG5')
ORDER BY DuracionProm_ms DESC;

/* ---------- 4. I/O por archivo de base de datos ---------- */
SELECT DB_NAME(vfs.database_id) AS BaseDatos,
       mf.name                  AS Archivo,
       mf.type_desc             AS Tipo,
       vfs.num_of_reads, vfs.num_of_bytes_read / 1024 AS KB_Leidos,
       vfs.num_of_writes, vfs.num_of_bytes_written / 1024 AS KB_Escritos,
       CASE WHEN vfs.num_of_reads  = 0 THEN 0 ELSE vfs.io_stall_read_ms  / vfs.num_of_reads  END AS LatenciaLectura_ms,
       CASE WHEN vfs.num_of_writes = 0 THEN 0 ELSE vfs.io_stall_write_ms / vfs.num_of_writes END AS LatenciaEscritura_ms
FROM sys.dm_io_virtual_file_stats(DB_ID(N'TiendaG5'), NULL) vfs
JOIN sys.master_files mf ON mf.database_id = vfs.database_id AND mf.file_id = vfs.file_id;

/* ---------- 5. BLOQUEOS actuales ---------- */
SELECT tl.request_session_id AS Sesion,
       DB_NAME(tl.resource_database_id) AS BaseDatos,
       tl.resource_type, tl.request_mode, tl.request_status,
       CASE WHEN tl.resource_type = 'OBJECT' THEN OBJECT_NAME(tl.resource_associated_entity_id, tl.resource_database_id) END AS Objeto
FROM sys.dm_tran_locks tl
WHERE tl.resource_database_id = DB_ID(N'TiendaG5')
ORDER BY tl.request_session_id;

SELECT session_id, blocking_session_id, wait_type, wait_time, wait_resource
FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;   -- vacío = sin bloqueos

/* ---------- 6. COMPORTAMIENTO GENERAL DE LA INSTANCIA ---------- */
-- Esperas principales (excluye esperas benignas de procesos internos)
SELECT TOP 10 wait_type, waiting_tasks_count,
       wait_time_ms, CAST(100.0 * wait_time_ms / SUM(wait_time_ms) OVER () AS DECIMAL(5,2)) AS Porcentaje
FROM sys.dm_os_wait_stats
WHERE wait_type NOT IN ('SLEEP_TASK','BROKER_TASK_STOP','BROKER_TO_FLUSH','SQLTRACE_BUFFER_FLUSH',
      'CLR_AUTO_EVENT','CLR_MANUAL_EVENT','LAZYWRITER_SLEEP','CHECKPOINT_QUEUE','WAITFOR',
      'XE_TIMER_EVENT','XE_DISPATCHER_WAIT','FT_IFTS_SCHEDULER_IDLE_WAIT','LOGMGR_QUEUE',
      'REQUEST_FOR_DEADLOCK_SEARCH','SLEEP_SYSTEMTASK','DIRTY_PAGE_POLL','HADR_FILESTREAM_IOMGR_IOCOMPLETION',
      'SP_SERVER_DIAGNOSTICS_SLEEP','BROKER_EVENTHANDLER','SQLTRACE_INCREMENTAL_FLUSH_SLEEP',
      'QDS_PERSIST_TASK_MAIN_LOOP_SLEEP','QDS_ASYNC_QUEUE','SOS_WORK_DISPATCHER','ONDEMAND_TASK_QUEUE',
      'SLEEP_DBSTARTUP','SLEEP_DCOMSTARTUP','SLEEP_MASTERDBREADY','SLEEP_MASTERMDREADY',
      'SLEEP_MASTERUPGRADED','SLEEP_MSDBSTARTUP','SLEEP_TEMPDBSTARTUP','PWAIT_EXTENSIBILITY_CLEANUP_TASK')
  AND wait_time_ms > 0
ORDER BY wait_time_ms DESC;

-- Contadores clave
SELECT RTRIM(counter_name) AS Contador, RTRIM(instance_name) AS Instancia, cntr_value AS Valor
FROM sys.dm_os_performance_counters
WHERE counter_name IN ('Page life expectancy','User Connections','Batch Requests/sec',
                       'Lock Waits/sec','Number of Deadlocks/sec','Buffer cache hit ratio')
  AND (instance_name IN ('', '_Total') OR object_name LIKE '%Buffer Manager%');

-- Memoria y CPU de la instancia
SELECT physical_memory_in_use_kb / 1024 AS MemoriaEnUso_MB,
       process_physical_memory_low, process_virtual_memory_low
FROM sys.dm_os_process_memory;

SELECT cpu_count AS CPUs, scheduler_count, sqlserver_start_time AS InstanciaIniciada
FROM sys.dm_os_sys_info;

-- Tamaño y uso de la base
USE TiendaG5;
EXEC sp_spaceused;
GO
