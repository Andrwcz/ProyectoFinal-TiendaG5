/* =====================================================================
   Script 01 (Seguridad): Logins, usuarios, roles y permisos
   Principio de mínimo privilegio: cada rol recibe SOLO lo que necesita.

   LOGIN (instancia)   USUARIO (TiendaG5)   ROL               FUNCIÓN
   login_cajero        usr_cajero           rol_ventas        Registrar ventas, consultar catálogo
   login_analista      usr_analista         rol_reportes      Solo lectura para reportes

   Los permisos EXECUTE sobre procedimientos y SELECT sobre la vista se
   otorgan en 03_Permisos_ObjetosProgramables.sql (después de crearlos).
   ===================================================================== */
USE master;
GO

/* ---------- 1. LOGINS (nivel instancia) ---------- */
IF SUSER_ID(N'login_cajero') IS NULL
    CREATE LOGIN login_cajero
        WITH PASSWORD = N'Cajero#G5_2026',
             DEFAULT_DATABASE = TiendaG5,
             CHECK_POLICY = ON,
             CHECK_EXPIRATION = OFF;
GO
IF SUSER_ID(N'login_analista') IS NULL
    CREATE LOGIN login_analista
        WITH PASSWORD = N'Analista#G5_2026',
             DEFAULT_DATABASE = TiendaG5,
             CHECK_POLICY = ON,
             CHECK_EXPIRATION = OFF;
GO

USE TiendaG5;
GO

/* ---------- 2. USUARIOS (nivel base de datos) ---------- */
IF USER_ID(N'usr_cajero') IS NULL
    CREATE USER usr_cajero   FOR LOGIN login_cajero   WITH DEFAULT_SCHEMA = dbo;
IF USER_ID(N'usr_analista') IS NULL
    CREATE USER usr_analista FOR LOGIN login_analista WITH DEFAULT_SCHEMA = dbo;
GO

/* ---------- 3. ROLES ---------- */
IF DATABASE_PRINCIPAL_ID(N'rol_ventas') IS NULL
    CREATE ROLE rol_ventas AUTHORIZATION dbo;
IF DATABASE_PRINCIPAL_ID(N'rol_reportes') IS NULL
    CREATE ROLE rol_reportes AUTHORIZATION dbo;
GO

/* ---------- 4. PERMISOS DIFERENCIADOS ---------- */
-- rol_ventas: ve el catálogo y los clientes; registra ventas SOLO a través
-- de dbo.sp_RegistrarVenta (EXECUTE se otorga en el script 03). No puede
-- insertar directo en las tablas de ventas, borrar, cambiar precios ni ver salarios.
GRANT SELECT ON dbo.Productos      TO rol_ventas;
GRANT SELECT ON dbo.Categorias     TO rol_ventas;
GRANT SELECT ON dbo.Clientes       TO rol_ventas;
GRANT INSERT ON dbo.Clientes       TO rol_ventas;
GRANT SELECT ON dbo.Ventas         TO rol_ventas;
GRANT SELECT ON dbo.DetalleVentas  TO rol_ventas;
DENY  DELETE ON dbo.Ventas         TO rol_ventas;
DENY  DELETE ON dbo.DetalleVentas  TO rol_ventas;
DENY  UPDATE ON dbo.Productos      TO rol_ventas;   -- no puede modificar precios ni stock a mano
DENY  SELECT ON dbo.Empleados      TO rol_ventas;   -- datos sensibles (salarios)
DENY  SELECT ON dbo.AuditoriaProductos TO rol_ventas;

-- rol_reportes: SOLO lectura de la información comercial.
GRANT SELECT ON dbo.Ventas         TO rol_reportes;
GRANT SELECT ON dbo.DetalleVentas  TO rol_reportes;
GRANT SELECT ON dbo.Productos      TO rol_reportes;
GRANT SELECT ON dbo.Categorias     TO rol_reportes;
GRANT SELECT ON dbo.Proveedores    TO rol_reportes;
GRANT SELECT ON dbo.Compras        TO rol_reportes;
GRANT SELECT ON dbo.DetalleCompras TO rol_reportes;
-- Puede ver empleados, pero NO la columna Salario (permiso a nivel de columna)
GRANT SELECT ON dbo.Empleados (EmpleadoID, Nombres, Apellidos, Cargo, Activo) TO rol_reportes;
DENY  INSERT, UPDATE, DELETE ON SCHEMA::dbo TO rol_reportes;
GO

/* ---------- 5. MIEMBROS DE ROLES ---------- */
ALTER ROLE rol_ventas   ADD MEMBER usr_cajero;
ALTER ROLE rol_reportes ADD MEMBER usr_analista;
GO

/* ---------- 6. Verificación de la configuración ---------- */
SELECT r.name AS Rol, m.name AS Miembro
FROM sys.database_role_members rm
JOIN sys.database_principals r ON r.principal_id = rm.role_principal_id
JOIN sys.database_principals m ON m.principal_id = rm.member_principal_id
WHERE r.name IN ('rol_ventas','rol_reportes');

SELECT pr.name               AS Principal,
       pe.state_desc         AS Estado,
       pe.permission_name    AS Permiso,
       ISNULL(OBJECT_NAME(pe.major_id), pe.class_desc) AS Objeto,
       COL_NAME(pe.major_id, pe.minor_id)              AS Columna
FROM sys.database_permissions pe
JOIN sys.database_principals pr ON pr.principal_id = pe.grantee_principal_id
WHERE pr.name IN ('rol_ventas','rol_reportes')
ORDER BY pr.name, Objeto, Permiso;
GO
