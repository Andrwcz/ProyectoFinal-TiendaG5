/* =====================================================================
   Script 02 (Seguridad): Permisos sobre objetos programables
   Ejecutar DESPUÉS de la carpeta 05_ObjetosProgramables.
   ---------------------------------------------------------------------
   Mínimo privilegio: el cajero NO tiene INSERT sobre Ventas ni
   DetalleVentas; solo puede vender a través de sp_RegistrarVenta, que
   valida todo. Por encadenamiento de propiedad (ownership chaining:
   procedimiento y tablas pertenecen a dbo) el procedimiento sí puede
   insertar en nombre del cajero.
   ===================================================================== */
USE TiendaG5;
GO

-- rol_ventas
GRANT EXECUTE ON dbo.sp_RegistrarVenta   TO rol_ventas;
GRANT SELECT  ON dbo.vw_InventarioEstado TO rol_ventas;
GRANT EXECUTE ON dbo.fn_EstadoStock      TO rol_ventas;

-- rol_reportes
GRANT EXECUTE ON dbo.sp_ConsultarVentas  TO rol_reportes;
GRANT SELECT  ON dbo.vw_InventarioEstado TO rol_reportes;
GRANT EXECUTE ON dbo.fn_EstadoStock      TO rol_reportes;
DENY  EXECUTE ON dbo.sp_RegistrarVenta   TO rol_reportes;   -- un analista nunca factura
GO

SELECT pr.name AS Rol, pe.state_desc AS Estado, pe.permission_name AS Permiso, OBJECT_NAME(pe.major_id) AS Objeto
FROM sys.database_permissions pe
JOIN sys.database_principals pr ON pr.principal_id = pe.grantee_principal_id
WHERE pr.name IN ('rol_ventas','rol_reportes') AND pe.permission_name = 'EXECUTE'
   OR (pr.name IN ('rol_ventas','rol_reportes') AND OBJECT_NAME(pe.major_id) = 'vw_InventarioEstado')
ORDER BY Rol, Objeto;
GO
