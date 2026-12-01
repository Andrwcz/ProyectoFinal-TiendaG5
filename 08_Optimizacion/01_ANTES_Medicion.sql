/* =====================================================================
   Optimización 01: ANTES (medición de la Versión 1.0)
   ---------------------------------------------------------------------
   Consulta elegida: "Historial de ventas de un producto en el año".
   Se usa en caja y en reportes cada vez que un cliente pregunta por un
   producto. La detectamos en Extended Events y en dm_exec_query_stats
   como la consulta con más lecturas.

   Problemas observados en la Versión 1.0:
     1. DetalleVentas NO tiene índice por ProductoID -> Clustered Index SCAN
        (lee TODA la tabla para encontrar unas pocas filas).
     2. El filtro YEAR(v.FechaVenta) = ... aplica una función sobre la
        columna -> NO es SARGable: no puede usar un índice por fecha.
     3. Ventas no tiene índice por FechaVenta.

   Activar en SSMS: "Include Actual Execution Plan" (Ctrl+M) y guardar
   captura del plan y de la pestaña Messages.
   ===================================================================== */
USE TiendaG5;
GO

/* Tabla de mediciones (en tempdb: no forma parte del modelo de negocio) */
IF OBJECT_ID('tempdb.dbo.MedicionesOptimizacion') IS NULL
    CREATE TABLE tempdb.dbo.MedicionesOptimizacion (
        Momento            VARCHAR(10)  NOT NULL,     -- ANTES / DESPUES
        Ejecuciones        INT          NOT NULL,
        DuracionTotal_ms   INT          NOT NULL,
        DuracionProm_ms    DECIMAL(10,4) NOT NULL,
        LecturasPorEjec    DECIMAL(10,2) NOT NULL,
        Fecha              DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
    );
DELETE FROM tempdb.dbo.MedicionesOptimizacion WHERE Momento = 'ANTES';
GO

/* Producto con más ventas (el caso más representativo) */
DECLARE @Producto INT = (SELECT TOP 1 ProductoID FROM dbo.DetalleVentas GROUP BY ProductoID ORDER BY COUNT(*) DESC);
SELECT @Producto AS ProductoAnalizado;

/* Estadísticas en caché frías para medir de forma justa */
CHECKPOINT;
DBCC DROPCLEANBUFFERS;   -- solo en ambiente de pruebas
DBCC FREEPROCCACHE;      -- solo en ambiente de pruebas

/* ---------- 1. Una ejecución con STATISTICS IO / TIME ---------- */
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

SELECT v.NumeroFactura, v.FechaVenta,
       CONCAT(c.Nombres, N' ', c.Apellidos) AS Cliente,
       dv.Cantidad, dv.Subtotal
FROM dbo.DetalleVentas dv
JOIN dbo.Ventas   v ON v.VentaID   = dv.VentaID
JOIN dbo.Clientes c ON c.ClienteID = v.ClienteID
WHERE dv.ProductoID = @Producto
  AND YEAR(v.FechaVenta) = YEAR(GETDATE())          -- no SARGable
  AND v.Estado = 'Completada'
ORDER BY v.FechaVenta DESC;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
/* Anotar de la pestaña Messages: "logical reads" por tabla y "elapsed time". */

/* ---------- 2. Carga repetida (simula uso real: 1,000 consultas) ---------- */
DECLARE @i INT = 0, @N INT = 1000,
        @t0 DATETIME2(7), @t1 DATETIME2(7),
        @r0 BIGINT, @r1 BIGINT,
        @f VARCHAR(20), @d DATETIME2(0), @cl NVARCHAR(130), @q INT, @s DECIMAL(12,2);

SELECT @r0 = logical_reads FROM sys.dm_exec_requests WHERE session_id = @@SPID;
SET @t0 = SYSDATETIME();
WHILE @i < @N
BEGIN
    SELECT @f = v.NumeroFactura, @d = v.FechaVenta, @cl = CONCAT(c.Nombres, N' ', c.Apellidos),
           @q = dv.Cantidad, @s = dv.Subtotal
    FROM dbo.DetalleVentas dv
    JOIN dbo.Ventas   v ON v.VentaID   = dv.VentaID
    JOIN dbo.Clientes c ON c.ClienteID = v.ClienteID
    WHERE dv.ProductoID = @Producto
      AND YEAR(v.FechaVenta) = YEAR(GETDATE())
      AND v.Estado = 'Completada'
    ORDER BY v.FechaVenta DESC;
    SET @i += 1;
END;
SET @t1 = SYSDATETIME();
SELECT @r1 = logical_reads FROM sys.dm_exec_requests WHERE session_id = @@SPID;

INSERT INTO tempdb.dbo.MedicionesOptimizacion (Momento, Ejecuciones, DuracionTotal_ms, DuracionProm_ms, LecturasPorEjec)
VALUES ('ANTES', @N, DATEDIFF(MILLISECOND, @t0, @t1),
        DATEDIFF(MICROSECOND, @t0, @t1) / 1000.0 / @N,
        (@r1 - @r0) * 1.0 / @N);

SELECT * FROM tempdb.dbo.MedicionesOptimizacion;
GO

/* ---------- 3. Evidencia adicional del motor ---------- */
-- Índices que SQL Server sugiere para esta base (missing indexes)
SELECT mid.statement AS Tabla, mid.equality_columns, mid.inequality_columns, mid.included_columns,
       migs.user_seeks, CAST(migs.avg_user_impact AS DECIMAL(5,1)) AS MejoraEstimadaPct
FROM sys.dm_db_missing_index_details mid
JOIN sys.dm_db_missing_index_groups mig        ON mig.index_handle = mid.index_handle
JOIN sys.dm_db_missing_index_group_stats migs  ON migs.group_handle = mig.index_group_handle
WHERE mid.database_id = DB_ID();

-- Fragmentación y páginas de las tablas involucradas
SELECT OBJECT_NAME(ips.object_id) AS Tabla, i.name AS Indice, ips.index_type_desc,
       ips.page_count, CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,2)) AS FragmentacionPct
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i ON i.object_id = ips.object_id AND i.index_id = ips.index_id
WHERE OBJECT_NAME(ips.object_id) IN ('DetalleVentas','Ventas');

-- Antigüedad de estadísticas
SELECT OBJECT_NAME(s.object_id) AS Tabla, s.name AS Estadistica,
       sp.last_updated, sp.rows, sp.modification_counter AS CambiosDesdeActualizacion
FROM sys.stats s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) sp
WHERE OBJECT_NAME(s.object_id) IN ('DetalleVentas','Ventas');
GO
