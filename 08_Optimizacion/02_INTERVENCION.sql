/* =====================================================================
   Optimización 02: INTERVENCIÓN
   ---------------------------------------------------------------------
   1. Creación de índice     : DetalleVentas(ProductoID) INCLUDE(...)
   2. Creación de índice     : Ventas(FechaVenta) INCLUDE(...)
   3. Mantenimiento          : REBUILD/REORGANIZE según fragmentación
   4. Estadísticas           : UPDATE STATISTICS ... WITH FULLSCAN
   5. Modificación de consulta: YEAR(FechaVenta) = X  ->  rango SARGable
                               (se encapsula en un procedimiento)
   ===================================================================== */
USE TiendaG5;
GO

/* 1. Índice de cobertura para buscar ventas por producto */
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_DetalleVentas_ProductoID' AND object_id = OBJECT_ID('dbo.DetalleVentas'))
    DROP INDEX IX_DetalleVentas_ProductoID ON dbo.DetalleVentas;
CREATE NONCLUSTERED INDEX IX_DetalleVentas_ProductoID
    ON dbo.DetalleVentas (ProductoID)
    INCLUDE (VentaID, Cantidad, Subtotal)
    WITH (FILLFACTOR = 90);
GO

/* 2. Índice por fecha de venta (reportes por rango de fechas) */
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Ventas_FechaVenta' AND object_id = OBJECT_ID('dbo.Ventas'))
    DROP INDEX IX_Ventas_FechaVenta ON dbo.Ventas;
CREATE NONCLUSTERED INDEX IX_Ventas_FechaVenta
    ON dbo.Ventas (FechaVenta)
    INCLUDE (NumeroFactura, ClienteID, EmpleadoID, Estado, Total);
GO

/* 3. Mantenimiento de índices existentes según fragmentación */
DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'ALTER INDEX ' + QUOTENAME(i.name) + N' ON dbo.' + QUOTENAME(t.name)
             + CASE WHEN ips.avg_fragmentation_in_percent > 30 THEN N' REBUILD;' ELSE N' REORGANIZE;' END + CHAR(10)
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i ON i.object_id = ips.object_id AND i.index_id = ips.index_id
JOIN sys.tables  t ON t.object_id = i.object_id
WHERE ips.avg_fragmentation_in_percent >= 5 AND i.name IS NOT NULL
  AND t.name IN ('DetalleVentas','Ventas','Productos','Clientes');
PRINT ISNULL(NULLIF(@sql, N''), N'No hay índices fragmentados.');
EXEC sys.sp_executesql @sql;
GO

/* 4. Estadísticas completas */
UPDATE STATISTICS dbo.DetalleVentas WITH FULLSCAN;
UPDATE STATISTICS dbo.Ventas        WITH FULLSCAN;
UPDATE STATISTICS dbo.Clientes      WITH FULLSCAN;
GO

/* 5. Consulta reescrita (SARGable) dentro de un procedimiento */
CREATE OR ALTER PROCEDURE dbo.sp_HistorialProducto
    @ProductoID INT,
    @Anio       INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Anio = ISNULL(@Anio, YEAR(GETDATE()));

    DECLARE @Desde DATETIME2(0) = DATEFROMPARTS(@Anio, 1, 1),
            @Hasta DATETIME2(0) = DATEFROMPARTS(@Anio + 1, 1, 1);

    SELECT v.NumeroFactura, v.FechaVenta,
           CONCAT(c.Nombres, N' ', c.Apellidos) AS Cliente,
           dv.Cantidad, dv.Subtotal
    FROM dbo.DetalleVentas dv
    JOIN dbo.Ventas   v ON v.VentaID   = dv.VentaID
    JOIN dbo.Clientes c ON c.ClienteID = v.ClienteID
    WHERE dv.ProductoID = @ProductoID
      AND v.FechaVenta >= @Desde          -- SARGable: usa IX_Ventas_FechaVenta / seek
      AND v.FechaVenta <  @Hasta
      AND v.Estado = 'Completada'
    ORDER BY v.FechaVenta DESC;
END;
GO
GRANT EXECUTE ON dbo.sp_HistorialProducto TO rol_ventas;
GRANT EXECUTE ON dbo.sp_HistorialProducto TO rol_reportes;
GO

SELECT name, type_desc FROM sys.indexes
WHERE object_id IN (OBJECT_ID('dbo.DetalleVentas'), OBJECT_ID('dbo.Ventas')) AND index_id > 0;
GO
