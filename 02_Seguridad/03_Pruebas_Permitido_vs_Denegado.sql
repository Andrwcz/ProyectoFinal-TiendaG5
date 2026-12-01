/* =====================================================================
   Script 03 (Seguridad): Demostración OPERACIÓN PERMITIDA vs DENEGADA
   Se usa EXECUTE AS LOGIN para suplantar a cada login sin cerrar sesión.
   (También se puede probar conectándose en SSMS con usuario/contraseña.)
   Ejecutar por bloques.
   ===================================================================== */
USE TiendaG5;
GO

/* =================== CAJERO (rol_ventas) =================== */
EXECUTE AS LOGIN = 'login_cajero';
SELECT SUSER_SNAME() AS LoginActual, USER_NAME() AS UsuarioBD;

-- ✅ PERMITIDO: consultar catálogo
SELECT TOP 5 Codigo, Nombre, PrecioVenta, Stock FROM dbo.Productos;

-- ✅ PERMITIDO: vender a través del procedimiento
DECLARE @P INT = (SELECT TOP 1 ProductoID FROM dbo.Productos WHERE Stock > 5 ORDER BY Stock DESC);
DECLARE @J NVARCHAR(200) = CONCAT('[{"ProductoID":', @P, ',"Cantidad":1}]');
EXEC dbo.sp_RegistrarVenta @ClienteID = 2, @EmpleadoID = 4, @MetodoPago = 'Efectivo', @Detalle = @J;

-- ❌ DENEGADO: insertar directo en Ventas (debe usar el procedimiento)
BEGIN TRY
    INSERT INTO dbo.Ventas (NumeroFactura, ClienteID, EmpleadoID, MetodoPago) VALUES ('F-HACK', 1, 3, 'Efectivo');
END TRY BEGIN CATCH PRINT 'DENEGADO -> ' + ERROR_MESSAGE(); END CATCH;

-- ❌ DENEGADO: cambiar precios
BEGIN TRY
    UPDATE dbo.Productos SET PrecioVenta = 1 WHERE ProductoID = 1;
END TRY BEGIN CATCH PRINT 'DENEGADO -> ' + ERROR_MESSAGE(); END CATCH;

-- ❌ DENEGADO: ver salarios
BEGIN TRY
    SELECT Nombres, Salario FROM dbo.Empleados;
END TRY BEGIN CATCH PRINT 'DENEGADO -> ' + ERROR_MESSAGE(); END CATCH;

-- ❌ DENEGADO: borrar facturas
BEGIN TRY
    DELETE FROM dbo.Ventas WHERE VentaID = 1;
END TRY BEGIN CATCH PRINT 'DENEGADO -> ' + ERROR_MESSAGE(); END CATCH;

REVERT;
GO

/* =================== ANALISTA (rol_reportes) =================== */
EXECUTE AS LOGIN = 'login_analista';
SELECT SUSER_SNAME() AS LoginActual, USER_NAME() AS UsuarioBD;

-- ✅ PERMITIDO: reporte parametrizado
DECLARE @Ini DATE = DATEADD(DAY, -7, CAST(GETDATE() AS DATE)), @Fin DATE = CAST(GETDATE() AS DATE);
EXEC dbo.sp_ConsultarVentas @FechaInicio = @Ini, @FechaFin = @Fin;

-- ✅ PERMITIDO: ver empleados SIN salario (permiso por columna)
SELECT EmpleadoID, Nombres, Apellidos, Cargo FROM dbo.Empleados;

-- ❌ DENEGADO: la columna Salario
BEGIN TRY
    SELECT Nombres, Salario FROM dbo.Empleados;
END TRY BEGIN CATCH PRINT 'DENEGADO -> ' + ERROR_MESSAGE(); END CATCH;

-- ❌ DENEGADO: modificar cualquier dato
BEGIN TRY
    UPDATE dbo.Clientes SET Ciudad = N'X' WHERE ClienteID = 1;
END TRY BEGIN CATCH PRINT 'DENEGADO -> ' + ERROR_MESSAGE(); END CATCH;

-- ❌ DENEGADO: registrar ventas
BEGIN TRY
    EXEC dbo.sp_RegistrarVenta 1, 3, 'Efectivo', N'[{"ProductoID":1,"Cantidad":1}]';
END TRY BEGIN CATCH PRINT 'DENEGADO -> ' + ERROR_MESSAGE(); END CATCH;

REVERT;
GO

SELECT SUSER_SNAME() AS LoginActual_DeVueltaAlAdmin;
GO
