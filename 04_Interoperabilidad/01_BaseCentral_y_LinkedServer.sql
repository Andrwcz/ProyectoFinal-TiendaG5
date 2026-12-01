/* =====================================================================
   Interoperabilidad 01: Comunicación con otra base de datos/instancia
   ---------------------------------------------------------------------
   Escenario real: la oficina central mantiene la LISTA DE PRECIOS
   OFICIAL en su propia base (CentralG5). La tienda (TiendaG5) consulta
   esa lista a través de un SERVIDOR VINCULADO (Linked Server) para
   detectar productos con precio diferente al oficial.

     TiendaG5 ──(LS_CENTRAL, login_enlace)──► CentralG5.dbo.ListaPreciosOficial

   Por defecto el Linked Server apunta a la MISMA instancia (@@SERVERNAME),
   lo que permite demostrar todo en una sola computadora. Si tienen una
   segunda instancia (p. ej. DESKTOP\SQLEXPRESS) u otra PC, solo cambien
   @Destino y creen CentralG5 + login_enlace en ese servidor.
   Requiere autenticación mixta (02_Seguridad/00_HabilitarModoMixto.sql).
   ===================================================================== */
USE master;
GO

/* ---------- 1. Base de datos "remota" ---------- */
IF DB_ID(N'CentralG5') IS NULL
    CREATE DATABASE CentralG5;
GO
USE CentralG5;
GO
IF OBJECT_ID(N'dbo.ListaPreciosOficial') IS NULL
CREATE TABLE dbo.ListaPreciosOficial (
    Codigo          VARCHAR(20)   NOT NULL CONSTRAINT PK_ListaPrecios PRIMARY KEY,
    PrecioOficial   DECIMAL(10,2) NOT NULL CONSTRAINT CK_ListaPrecios_Precio CHECK (PrecioOficial > 0),
    VigenteDesde    DATE          NOT NULL CONSTRAINT DF_ListaPrecios_Fecha DEFAULT (CAST(GETDATE() AS DATE))
);
GO
-- La central publica sus precios (algunos difieren de los de la tienda)
TRUNCATE TABLE dbo.ListaPreciosOficial;
INSERT INTO dbo.ListaPreciosOficial (Codigo, PrecioOficial)
SELECT Codigo,
       CASE WHEN ProductoID % 10 = 0 THEN CAST(ROUND(PrecioVenta * 1.10, 2) AS DECIMAL(10,2))
            ELSE PrecioVenta END
FROM TiendaG5.dbo.Productos;
GO

/* ---------- 2. Configuración de AUTENTICACIÓN en el servidor destino ---------- */
USE master;
GO
IF SUSER_ID(N'login_enlace') IS NULL
    CREATE LOGIN login_enlace WITH PASSWORD = N'Enlace#G5_2026', DEFAULT_DATABASE = CentralG5, CHECK_POLICY = ON;
GO
USE CentralG5;
GO
IF USER_ID(N'usr_enlace') IS NULL
    CREATE USER usr_enlace FOR LOGIN login_enlace;
GRANT SELECT ON dbo.ListaPreciosOficial TO usr_enlace;   -- solo lectura: mínimo privilegio
GO

/* ---------- 3. Servidor vinculado ---------- */
USE master;
GO
IF EXISTS (SELECT 1 FROM sys.servers WHERE name = N'LS_CENTRAL')
    EXEC sp_dropserver @server = N'LS_CENTRAL', @droplogins = 'droplogins';
GO

DECLARE @Destino NVARCHAR(128) = @@SERVERNAME;   -- <-- cambiar si se usa otra instancia
EXEC sp_addlinkedserver
     @server     = N'LS_CENTRAL',
     @srvproduct = N'',
     @provider   = N'MSOLEDBSQL',
     @datasrc    = @Destino,
     @catalog    = N'CentralG5',
     @provstr    = N'Encrypt=Optional;TrustServerCertificate=Yes';
GO
-- Nota: si MSOLEDBSQL no existe en su equipo, use @provider = N'SQLNCLI11'
--       (y quite @provstr).

/* Mapeo de logins: cualquier login local se conecta al remoto como login_enlace */
EXEC sp_addlinkedsrvlogin
     @rmtsrvname  = N'LS_CENTRAL',
     @useself     = N'FALSE',
     @locallogin  = NULL,
     @rmtuser     = N'login_enlace',
     @rmtpassword = N'Enlace#G5_2026';
GO

EXEC sp_serveroption N'LS_CENTRAL', N'data access', N'true';
EXEC sp_serveroption N'LS_CENTRAL', N'rpc out',     N'true';
GO

/* ---------- 4. VALIDACIÓN DE CONECTIVIDAD ---------- */
BEGIN TRY
    EXEC sp_testlinkedserver N'LS_CENTRAL';
    PRINT 'Conectividad con LS_CENTRAL: OK';
END TRY
BEGIN CATCH
    PRINT 'Fallo de conectividad: ' + ERROR_MESSAGE();
END CATCH;
GO

-- ¿Con qué login y en qué servidor estamos del otro lado?
SELECT * FROM OPENQUERY(LS_CENTRAL, 'SELECT @@SERVERNAME AS ServidorRemoto, SUSER_SNAME() AS LoginRemoto, DB_NAME() AS BaseRemota');

-- Consulta con nombre de 4 partes
SELECT TOP 5 * FROM LS_CENTRAL.CentralG5.dbo.ListaPreciosOficial;
GO

-- Configuración registrada
SELECT s.name, s.product, s.provider, s.data_source, s.catalog, s.is_data_access_enabled, s.is_rpc_out_enabled,
       ll.uses_self_credential, ll.remote_name
FROM sys.servers s
LEFT JOIN sys.linked_logins ll ON ll.server_id = s.server_id
WHERE s.name = N'LS_CENTRAL';
GO
