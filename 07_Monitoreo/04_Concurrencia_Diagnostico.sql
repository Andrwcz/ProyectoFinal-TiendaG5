/* =====================================================================
   Concurrencia - SESIÓN C (diagnóstico)
   Ejecutar en una TERCERA ventana mientras B está bloqueada.
   Identifica: sesión bloqueadora, sesión bloqueada, causa y tipo de espera.
   REGLA: no se finaliza ninguna sesión sin explicar primero la causa.
   ===================================================================== */
USE master;
GO

/* 1. ¿Quién bloquea a quién? */
SELECT r.session_id            AS SesionBloqueada,
       r.blocking_session_id   AS SesionBloqueadora,
       r.wait_type             AS TipoEspera,        -- esperado: LCK_M_X (o LCK_M_U)
       r.wait_time / 1000.0    AS SegundosEsperando,
       r.wait_resource         AS RecursoEsperado,   -- KEY: id_bd:hobt_id (hash de la fila)
       r.command,
       t.text                  AS SentenciaBloqueada
FROM sys.dm_exec_requests r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE r.blocking_session_id <> 0;

/* 2. ¿Qué hizo la sesión bloqueadora? (está inactiva, por eso no aparece en requests) */
SELECT s.session_id         AS SesionBloqueadora,
       s.login_name, s.host_name, s.program_name,
       s.status             AS Estado,             -- 'sleeping' = esperando al usuario
       s.open_transaction_count AS TransaccionesAbiertas,
       s.last_request_end_time,
       t.text               AS UltimaSentencia
FROM sys.dm_exec_sessions s
JOIN sys.dm_exec_connections c ON c.session_id = s.session_id
CROSS APPLY sys.dm_exec_sql_text(c.most_recent_sql_handle) t
WHERE s.session_id IN (SELECT blocking_session_id FROM sys.dm_exec_requests WHERE blocking_session_id <> 0);

/* 3. Bloqueos de ambas sesiones sobre TiendaG5 */
SELECT tl.request_session_id AS Sesion,
       tl.resource_type      AS TipoRecurso,       -- OBJECT / PAGE / KEY
       tl.request_mode       AS Modo,              -- IX, X, U ...
       tl.request_status     AS Estado,            -- GRANT (concedido) / WAIT (esperando)
       tl.resource_description,
       COALESCE(OBJECT_NAME(p.object_id, tl.resource_database_id),
                OBJECT_NAME(tl.resource_associated_entity_id, tl.resource_database_id)) AS Objeto
FROM sys.dm_tran_locks tl
LEFT JOIN TiendaG5.sys.partitions p ON p.hobt_id = tl.resource_associated_entity_id
WHERE tl.resource_database_id = DB_ID(N'TiendaG5')
  AND tl.resource_type <> 'DATABASE'
ORDER BY tl.request_session_id, tl.resource_type;

/* 4. Transacción abierta de la bloqueadora */
SELECT st.session_id, at.transaction_id, at.name, at.transaction_begin_time,
       DATEDIFF(SECOND, at.transaction_begin_time, GETDATE()) AS SegundosAbierta
FROM sys.dm_tran_session_transactions st
JOIN sys.dm_tran_active_transactions at ON at.transaction_id = st.transaction_id
WHERE st.session_id IN (SELECT blocking_session_id FROM sys.dm_exec_requests WHERE blocking_session_id <> 0);

/* 5. Vista rápida clásica */
EXEC sp_who2;
GO

/* =====================================================================
   EXPLICACIÓN (decirla ANTES de liberar):
   - Sesión A ejecutó un UPDATE dentro de BEGIN TRANSACTION y no hizo
     COMMIT. SQL Server mantiene un bloqueo EXCLUSIVO (X) sobre la
     fila (KEY) de P0001 hasta que la transacción termine.
   - Sesión B intenta un UPDATE sobre la MISMA fila y necesita también un
     bloqueo X (o U), que es incompatible con el X de A. Queda en estado
     WAIT con tipo de espera LCK_M_X / LCK_M_U.
   - No es un deadlock: A no espera nada de B; basta con que A termine.
   SOLUCIÓN CORRECTA: en la Sesión A ejecutar COMMIT (o ROLLBACK).
   SOLUCIÓN DE EMERGENCIA (solo si el usuario de A no responde):
     KILL <SesionBloqueadora>;   -- revierte la transacción de A
   PREVENCIÓN: transacciones cortas, nunca esperar interacción del
   usuario con una transacción abierta, SET LOCK_TIMEOUT en la aplicación.
   ===================================================================== */
