/* =====================================================================
   Script 03: Verificación y marca formal de la VERSIÓN 1.0
   "VERSIÓN 1.0 - BASE DE DATOS FUNCIONAL"
   Este estado sirve como punto de comparación para la Versión 2.0.
   ===================================================================== */
USE TiendaG5;
GO

-- Marca de versión guardada como propiedad extendida de la base de datos
IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE class = 0 AND name = N'Version')
    EXEC sys.sp_updateextendedproperty @name = N'Version', @value = N'1.0 - Base de datos funcional';
ELSE
    EXEC sys.sp_addextendedproperty   @name = N'Version', @value = N'1.0 - Base de datos funcional';
GO

/* 1. Inventario de objetos del estado inicial */
SELECT type_desc AS TipoObjeto, COUNT(*) AS Cantidad
FROM sys.objects
WHERE is_ms_shipped = 0
GROUP BY type_desc
ORDER BY type_desc;

/* 2. Requisitos mínimos */
SELECT 'Tablas'               AS Requisito, COUNT(*) AS Valor, '8 a 10' AS Esperado FROM sys.tables WHERE is_ms_shipped = 0
UNION ALL
SELECT 'Claves foráneas',      COUNT(*), '>= 5'  FROM sys.foreign_keys
UNION ALL
SELECT 'Restricciones CHECK',  COUNT(*), '>= 1'  FROM sys.check_constraints
UNION ALL
SELECT 'Restricciones UNIQUE', COUNT(*), '>= 1'  FROM sys.key_constraints WHERE type = 'UQ'
UNION ALL
SELECT 'Índices adicionales (no PK, no UNIQUE)', COUNT(*), '>= 3'
FROM sys.indexes i JOIN sys.tables t ON t.object_id = i.object_id
WHERE i.is_primary_key = 0 AND i.is_unique_constraint = 0 AND i.type > 0
UNION ALL
SELECT 'Registros totales', SUM(p.rows), '1,000 a 3,000'
FROM sys.partitions p JOIN sys.tables t ON t.object_id = p.object_id
WHERE p.index_id IN (0,1) AND t.name <> 'AuditoriaProductos';

/* 3. Pruebas rápidas de integridad (deben FALLAR por las restricciones) */
BEGIN TRY
    INSERT INTO dbo.Productos (Codigo, Nombre, CategoriaID, ProveedorID, PrecioCompra, PrecioVenta, Stock)
    VALUES ('PX001', N'Prueba', 1, 1, 100, 50, 10);      -- PrecioVenta < PrecioCompra
END TRY
BEGIN CATCH
    PRINT 'CHECK OK -> ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    INSERT INTO dbo.Clientes (Cedula, Nombres, Apellidos, Email, Ciudad)
    VALUES ('NUEVA-01', N'Prueba', N'Duplicado', 'cliente1@correo.com', N'Managua');  -- email repetido
END TRY
BEGIN CATCH
    PRINT 'UNIQUE OK -> ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    INSERT INTO dbo.Ventas (NumeroFactura, ClienteID, EmpleadoID, MetodoPago)
    VALUES ('F-TEST', 99999, 1, 'Efectivo');            -- cliente inexistente
END TRY
BEGIN CATCH
    PRINT 'FOREIGN KEY OK -> ' + ERROR_MESSAGE();
END CATCH;
GO

SELECT name AS Propiedad, value AS Valor
FROM sys.extended_properties WHERE class = 0 AND name = N'Version';
GO
