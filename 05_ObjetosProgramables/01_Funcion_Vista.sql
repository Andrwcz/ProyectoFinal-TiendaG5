/* =====================================================================
   Objetos programables 01: Función y vista
   ---------------------------------------------------------------------
   fn_EstadoStock: clasifica las existencias de un producto comparando
   el stock actual con el stock mínimo. Necesidad real: el encargado de
   bodega debe saber qué reabastecer primero.
       Agotado  -> Stock = 0
       Crítico  -> Stock <= 50% del mínimo
       Bajo     -> Stock <= mínimo
       Normal   -> Stock > mínimo
   ===================================================================== */
USE TiendaG5;
GO

CREATE OR ALTER FUNCTION dbo.fn_EstadoStock
(
    @Stock        INT,
    @StockMinimo  INT
)
RETURNS VARCHAR(10)
WITH SCHEMABINDING
AS
BEGIN
    RETURN CASE
              WHEN @Stock IS NULL OR @StockMinimo IS NULL THEN 'Sin datos'
              WHEN @Stock = 0                             THEN 'Agotado'
              WHEN @Stock <= @StockMinimo / 2.0           THEN 'Crítico'
              WHEN @Stock <= @StockMinimo                 THEN 'Bajo'
              ELSE 'Normal'
           END;
END;
GO

/* Vista que usa la función: inventario con estado y valor en bodega */
CREATE OR ALTER VIEW dbo.vw_InventarioEstado
AS
SELECT p.ProductoID,
       p.Codigo,
       p.Nombre,
       c.Nombre                                   AS Categoria,
       pr.NombreEmpresa                           AS Proveedor,
       p.Stock,
       p.StockMinimo,
       dbo.fn_EstadoStock(p.Stock, p.StockMinimo) AS EstadoStock,
       p.PrecioVenta,
       CAST(p.Stock * p.PrecioCompra AS DECIMAL(14,2)) AS ValorInventario
FROM dbo.Productos   p
JOIN dbo.Categorias  c  ON c.CategoriaID  = p.CategoriaID
JOIN dbo.Proveedores pr ON pr.ProveedorID = p.ProveedorID
WHERE p.Activo = 1;
GO

/* Pruebas */
SELECT dbo.fn_EstadoStock(0, 10)  AS Caso1_Agotado,
       dbo.fn_EstadoStock(4, 10)  AS Caso2_Critico,
       dbo.fn_EstadoStock(9, 10)  AS Caso3_Bajo,
       dbo.fn_EstadoStock(50, 10) AS Caso4_Normal;

SELECT EstadoStock, COUNT(*) AS Productos, SUM(ValorInventario) AS ValorTotal
FROM dbo.vw_InventarioEstado
GROUP BY EstadoStock
ORDER BY Productos DESC;
GO
