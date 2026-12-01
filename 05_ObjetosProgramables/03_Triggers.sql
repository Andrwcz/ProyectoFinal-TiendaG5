/* =====================================================================
   Objetos programables 03: Triggers
   ---------------------------------------------------------------------
   trg_DetalleVentas_Stock     -> REGLA DE NEGOCIO / reacción automática
       Al insertar o eliminar líneas de venta: valida stock, ajusta el
       inventario y recalcula el total de las facturas afectadas.
   trg_Productos_Auditoria     -> AUDITORÍA
       Registra INSERT, DELETE y cambios de precio o stock en
       AuditoriaProductos (quién, cuándo, desde qué equipo, antes/después).

   Ambos triggers trabajan por CONJUNTOS (inserted/deleted agrupados),
   por lo que funcionan correctamente con operaciones multi-fila.
   ===================================================================== */
USE TiendaG5;
GO

/* ---------------------------------------------------------------------
   1. Regla de negocio: control de inventario y total de factura
   --------------------------------------------------------------------- */
CREATE OR ALTER TRIGGER dbo.trg_DetalleVentas_Stock
ON dbo.DetalleVentas
AFTER INSERT, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    -- Movimiento neto por producto (ventas restan, eliminaciones devuelven)
    DECLARE @Mov TABLE (ProductoID INT PRIMARY KEY, Neto INT NOT NULL);

    INSERT INTO @Mov (ProductoID, Neto)
    SELECT ProductoID, SUM(Cant)
    FROM (SELECT ProductoID,  Cantidad AS Cant FROM inserted
          UNION ALL
          SELECT ProductoID, -Cantidad        FROM deleted) x
    GROUP BY ProductoID;

    -- Regla: no se puede vender más de lo que hay en existencia
    IF EXISTS (SELECT 1 FROM @Mov m
               JOIN dbo.Productos p ON p.ProductoID = m.ProductoID
               WHERE p.Stock - m.Neto < 0)
    BEGIN
        DECLARE @Lista NVARCHAR(400) =
            (SELECT STRING_AGG(CONCAT(p.Codigo, ' (hay ', p.Stock, ', se piden ', m.Neto, ')'), ', ')
             FROM @Mov m JOIN dbo.Productos p ON p.ProductoID = m.ProductoID
             WHERE p.Stock - m.Neto < 0);
        DECLARE @Msg NVARCHAR(2048) = CONCAT(N'Stock insuficiente: ', @Lista);
        ROLLBACK TRANSACTION;
        THROW 50100, @Msg, 1;
    END;

    -- Reacción automática 1: actualizar inventario
    UPDATE p
       SET p.Stock = p.Stock - m.Neto
    FROM dbo.Productos p
    JOIN @Mov m ON m.ProductoID = p.ProductoID
    WHERE m.Neto <> 0;

    -- Reacción automática 2: recalcular total de las facturas afectadas
    UPDATE v
       SET v.Total = ISNULL(t.Total, 0)
    FROM dbo.Ventas v
    JOIN (SELECT VentaID FROM inserted UNION SELECT VentaID FROM deleted) a
      ON a.VentaID = v.VentaID
    OUTER APPLY (SELECT SUM(dv.Subtotal) AS Total
                 FROM dbo.DetalleVentas dv
                 WHERE dv.VentaID = v.VentaID) t;
END;
GO

/* ---------------------------------------------------------------------
   2. Auditoría de productos
   --------------------------------------------------------------------- */
CREATE OR ALTER TRIGGER dbo.trg_Productos_Auditoria
ON dbo.Productos
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AuditoriaProductos
        (ProductoID, Operacion, PrecioVentaAntes, PrecioVentaDespues, StockAntes, StockDespues, Usuario, Equipo)
    SELECT COALESCE(i.ProductoID, d.ProductoID),
           CASE WHEN d.ProductoID IS NULL THEN 'INSERT'
                WHEN i.ProductoID IS NULL THEN 'DELETE'
                ELSE 'UPDATE' END,
           d.PrecioVenta, i.PrecioVenta,
           d.Stock,       i.Stock,
           ORIGINAL_LOGIN(),     -- login real aunque se use EXECUTE AS
           HOST_NAME()
    FROM inserted i
    FULL OUTER JOIN deleted d ON d.ProductoID = i.ProductoID
    WHERE d.ProductoID IS NULL                         -- INSERT
       OR i.ProductoID IS NULL                         -- DELETE
       OR i.PrecioVenta <> d.PrecioVenta               -- cambio de precio
       OR i.Stock       <> d.Stock;                    -- cambio de stock
END;
GO
