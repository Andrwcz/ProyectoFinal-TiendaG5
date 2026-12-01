/* =====================================================================
   Optimización 03: DESPUÉS (misma medición) + comparación
   Activar "Include Actual Execution Plan" (Ctrl+M) para comparar:
     ANTES   : Clustered Index SCAN en DetalleVentas (+ Scan en Ventas)
     DESPUÉS : Index SEEK en IX_DetalleVentas_ProductoID
   ===================================================================== */
USE TiendaG5;
GO
DELETE FROM tempdb.dbo.MedicionesOptimizacion WHERE Momento = 'DESPUES';
GO

DECLARE @Producto INT = (SELECT TOP 1 ProductoID FROM dbo.DetalleVentas GROUP BY ProductoID ORDER BY COUNT(*) DESC);
DECLARE @Desde DATETIME2(0) = DATEFROMPARTS(YEAR(GETDATE()), 1, 1),
        @Hasta DATETIME2(0) = DATEFROMPARTS(YEAR(GETDATE()) + 1, 1, 1);

CHECKPOINT;
DBCC DROPCLEANBUFFERS;
DBCC FREEPROCCACHE;

/* ---------- 1. Una ejecución con STATISTICS IO / TIME ---------- */
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

EXEC dbo.sp_HistorialProducto @ProductoID = @Producto;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

/* ---------- 2. Misma carga repetida: 1,000 consultas ---------- */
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
      AND v.FechaVenta >= @Desde
      AND v.FechaVenta <  @Hasta
      AND v.Estado = 'Completada'
    ORDER BY v.FechaVenta DESC;
    SET @i += 1;
END;
SET @t1 = SYSDATETIME();
SELECT @r1 = logical_reads FROM sys.dm_exec_requests WHERE session_id = @@SPID;

INSERT INTO tempdb.dbo.MedicionesOptimizacion (Momento, Ejecuciones, DuracionTotal_ms, DuracionProm_ms, LecturasPorEjec)
VALUES ('DESPUES', @N, DATEDIFF(MILLISECOND, @t0, @t1),
        DATEDIFF(MICROSECOND, @t0, @t1) / 1000.0 / @N,
        (@r1 - @r0) * 1.0 / @N);
GO

/* ---------- 3. EVIDENCIA: comparación ANTES vs DESPUÉS ---------- */
SELECT a.DuracionTotal_ms  AS Antes_DuracionTotal_ms,
       d.DuracionTotal_ms  AS Despues_DuracionTotal_ms,
       a.LecturasPorEjec   AS Antes_LecturasPorConsulta,
       d.LecturasPorEjec   AS Despues_LecturasPorConsulta,
       CAST(100.0 * (a.DuracionTotal_ms - d.DuracionTotal_ms) / NULLIF(a.DuracionTotal_ms, 0) AS DECIMAL(6,1)) AS MejoraTiempoPct,
       CAST(100.0 * (a.LecturasPorEjec  - d.LecturasPorEjec)  / NULLIF(a.LecturasPorEjec, 0)  AS DECIMAL(6,1)) AS MejoraLecturasPct
FROM tempdb.dbo.MedicionesOptimizacion a
CROSS JOIN tempdb.dbo.MedicionesOptimizacion d
WHERE a.Momento = 'ANTES' AND d.Momento = 'DESPUES';

-- El índice nuevo realmente se usa
SELECT OBJECT_NAME(us.object_id) AS Tabla, i.name AS Indice,
       us.user_seeks, us.user_scans, us.user_lookups, us.last_user_seek
FROM sys.dm_db_index_usage_stats us
JOIN sys.indexes i ON i.object_id = us.object_id AND i.index_id = us.index_id
WHERE us.database_id = DB_ID() AND i.name IN ('IX_DetalleVentas_ProductoID','IX_Ventas_FechaVenta');
GO
/* Interpretación: con pocos miles de filas la diferencia en milisegundos
   es pequeña, pero las LECTURAS LÓGICAS por consulta bajan y el plan pasa
   de SCAN a SEEK. Las lecturas crecen con el tamaño de la tabla en un
   scan, mientras que un seek se mantiene casi constante: la mejora es
   mayor a medida que la tienda acumula ventas. */
