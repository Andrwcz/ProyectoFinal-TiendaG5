/* =====================================================================
   Objetos programables 04: Pruebas para la defensa
   Ejecutar por secciones (seleccionar bloque + F5).
   ===================================================================== */
USE TiendaG5;
GO

/* ===== A. Procedimiento de consulta parametrizada ===== */
DECLARE @Ini DATE = DATEADD(MONTH, -1, CAST(GETDATE() AS DATE)),
        @Fin DATE = CAST(GETDATE() AS DATE);
EXEC dbo.sp_ConsultarVentas @FechaInicio = @Ini, @FechaFin = @Fin;                    -- todo el mes
EXEC dbo.sp_ConsultarVentas @FechaInicio = @Ini, @FechaFin = @Fin, @CategoriaID = 2;  -- solo Bebidas
GO
-- Validación: fechas invertidas -> error controlado
EXEC dbo.sp_ConsultarVentas @FechaInicio = '2026-12-31', @FechaFin = '2026-01-01';
GO

/* ===== B. Procedimiento de modificación con validaciones ===== */
-- Producto con buen stock para la prueba
DECLARE @P1 INT = (SELECT TOP 1 ProductoID FROM dbo.Productos WHERE Stock >= 20 ORDER BY ProductoID);
DECLARE @P2 INT = (SELECT TOP 1 ProductoID FROM dbo.Productos WHERE Stock >= 20 AND ProductoID > @P1 ORDER BY ProductoID);
SELECT ProductoID, Codigo, Nombre, Stock FROM dbo.Productos WHERE ProductoID IN (@P1, @P2);   -- ANTES

DECLARE @json NVARCHAR(MAX) = CONCAT('[{"ProductoID":', @P1, ',"Cantidad":3},{"ProductoID":', @P2, ',"Cantidad":2,"Descuento":10}]');
DECLARE @Id INT, @Fac VARCHAR(20);
EXEC dbo.sp_RegistrarVenta @ClienteID = 1, @EmpleadoID = 3, @MetodoPago = 'Tarjeta',
                           @Detalle = @json, @VentaID = @Id OUTPUT, @Factura = @Fac OUTPUT;

SELECT ProductoID, Codigo, Nombre, Stock FROM dbo.Productos WHERE ProductoID IN (@P1, @P2);   -- DESPUÉS (stock descontado por el trigger)
SELECT * FROM dbo.DetalleVentas WHERE VentaID = @Id;
GO

-- Validaciones que deben FALLAR
BEGIN TRY EXEC dbo.sp_RegistrarVenta 99999, 3, 'Efectivo', N'[{"ProductoID":1,"Cantidad":1}]'; END TRY
BEGIN CATCH PRINT CONCAT('Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH;      -- cliente inexistente

BEGIN TRY EXEC dbo.sp_RegistrarVenta 1, 7, 'Efectivo', N'[{"ProductoID":1,"Cantidad":1}]'; END TRY
BEGIN CATCH PRINT CONCAT('Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH;      -- bodeguero no vende

BEGIN TRY EXEC dbo.sp_RegistrarVenta 1, 3, 'Bitcoin', N'[{"ProductoID":1,"Cantidad":1}]'; END TRY
BEGIN CATCH PRINT CONCAT('Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH;      -- método de pago

BEGIN TRY EXEC dbo.sp_RegistrarVenta 1, 3, 'Efectivo', N'[{"ProductoID":1,"Cantidad":1},{"ProductoID":1,"Cantidad":2}]'; END TRY
BEGIN CATCH PRINT CONCAT('Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH;      -- producto repetido

BEGIN TRY EXEC dbo.sp_RegistrarVenta 1, 3, 'Efectivo', N'[{"ProductoID":1,"Cantidad":100000}]'; END TRY
BEGIN CATCH PRINT CONCAT('Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH;      -- stock insuficiente
GO

/* ===== C. Trigger de regla de negocio con MÚLTIPLES registros ===== */
-- Una sola sentencia INSERT agrega 3 líneas a una venta existente
DECLARE @V INT = (SELECT MAX(VentaID) FROM dbo.Ventas);
SELECT TOP 3 ProductoID, Stock INTO #Antes
FROM dbo.Productos p
WHERE Stock >= 10 AND NOT EXISTS (SELECT 1 FROM dbo.DetalleVentas d WHERE d.VentaID = @V AND d.ProductoID = p.ProductoID)
ORDER BY ProductoID DESC;

SELECT 'Total antes' AS Momento, Total FROM dbo.Ventas WHERE VentaID = @V;

INSERT INTO dbo.DetalleVentas (VentaID, ProductoID, Cantidad, PrecioUnitario)
SELECT @V, a.ProductoID, 1, p.PrecioVenta
FROM #Antes a JOIN dbo.Productos p ON p.ProductoID = a.ProductoID;

SELECT a.ProductoID, a.Stock AS StockAntes, p.Stock AS StockDespues     -- cada uno bajó 1
FROM #Antes a JOIN dbo.Productos p ON p.ProductoID = a.ProductoID;
SELECT 'Total después' AS Momento, Total FROM dbo.Ventas WHERE VentaID = @V;

-- Eliminación multi-fila: el stock se devuelve
DELETE dv FROM dbo.DetalleVentas dv JOIN #Antes a ON a.ProductoID = dv.ProductoID WHERE dv.VentaID = @V;
SELECT a.ProductoID, a.Stock AS StockOriginal, p.Stock AS StockRestaurado
FROM #Antes a JOIN dbo.Productos p ON p.ProductoID = a.ProductoID;
DROP TABLE #Antes;
GO

/* ===== D. Trigger de auditoría con MÚLTIPLES registros ===== */
-- Aumento de 5% a toda la categoría Bebidas (varias filas en una sentencia)
UPDATE dbo.Productos SET PrecioVenta = ROUND(PrecioVenta * 1.05, 2) WHERE CategoriaID = 2;

SELECT TOP 30 a.AuditoriaID, p.Codigo, a.Operacion, a.PrecioVentaAntes, a.PrecioVentaDespues,
       a.StockAntes, a.StockDespues, a.Usuario, a.Equipo, a.Fecha
FROM dbo.AuditoriaProductos a
JOIN dbo.Productos p ON p.ProductoID = a.ProductoID
ORDER BY a.AuditoriaID DESC;
GO
