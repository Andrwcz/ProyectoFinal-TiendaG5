/* =====================================================================
   PROYECTO FINAL - Administración y Gestión de Bases de Datos
   Grupo 5 - Dominio: Tienda (ventas e inventario)
   Script 01: Creación de la base de datos TiendaG5  (VERSIÓN 1.0)
   Motor: SQL Server 2019/2022 (Developer Edition)
   ---------------------------------------------------------------------
   Contenido:
     - 10 tablas relacionadas
     - PK en todas las tablas
     - 10 relaciones por FK
     - NOT NULL, CHECK, UNIQUE, DEFAULT
     - 3 índices adicionales a las PK
   ===================================================================== */
USE master;
GO

IF DB_ID(N'TiendaG5') IS NOT NULL
BEGIN
    ALTER DATABASE TiendaG5 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE TiendaG5;
END
GO

CREATE DATABASE TiendaG5;
GO

-- Modelo de recuperación FULL: permite respaldos de log y restauración a un punto en el tiempo
ALTER DATABASE TiendaG5 SET RECOVERY FULL;
GO

USE TiendaG5;
GO

/* ---------------------------------------------------------------------
   1. Categorias
   --------------------------------------------------------------------- */
CREATE TABLE dbo.Categorias (
    CategoriaID   INT IDENTITY(1,1) NOT NULL,
    Nombre        NVARCHAR(60)      NOT NULL,
    Descripcion   NVARCHAR(200)     NULL,
    Activa        BIT               NOT NULL CONSTRAINT DF_Categorias_Activa DEFAULT (1),
    CONSTRAINT PK_Categorias        PRIMARY KEY (CategoriaID),
    CONSTRAINT UQ_Categorias_Nombre UNIQUE (Nombre)
);
GO

/* ---------------------------------------------------------------------
   2. Proveedores
   --------------------------------------------------------------------- */
CREATE TABLE dbo.Proveedores (
    ProveedorID    INT IDENTITY(1,1) NOT NULL,
    NombreEmpresa  NVARCHAR(100)     NOT NULL,
    RUC            VARCHAR(20)       NOT NULL,
    Telefono       VARCHAR(15)       NOT NULL,
    Email          VARCHAR(100)      NOT NULL,
    Ciudad         NVARCHAR(50)      NOT NULL,
    Activo         BIT               NOT NULL CONSTRAINT DF_Proveedores_Activo DEFAULT (1),
    CONSTRAINT PK_Proveedores        PRIMARY KEY (ProveedorID),
    CONSTRAINT UQ_Proveedores_RUC    UNIQUE (RUC),
    CONSTRAINT UQ_Proveedores_Email  UNIQUE (Email),
    CONSTRAINT CK_Proveedores_Email  CHECK (Email LIKE '%_@_%._%')
);
GO

/* ---------------------------------------------------------------------
   3. Productos
   --------------------------------------------------------------------- */
CREATE TABLE dbo.Productos (
    ProductoID     INT IDENTITY(1,1) NOT NULL,
    Codigo         VARCHAR(20)       NOT NULL,
    Nombre         NVARCHAR(100)     NOT NULL,
    CategoriaID    INT               NOT NULL,
    ProveedorID    INT               NOT NULL,
    PrecioCompra   DECIMAL(10,2)     NOT NULL,
    PrecioVenta    DECIMAL(10,2)     NOT NULL,
    Stock          INT               NOT NULL CONSTRAINT DF_Productos_Stock DEFAULT (0),
    StockMinimo    INT               NOT NULL CONSTRAINT DF_Productos_StockMin DEFAULT (5),
    Activo         BIT               NOT NULL CONSTRAINT DF_Productos_Activo DEFAULT (1),
    FechaRegistro  DATETIME2(0)      NOT NULL CONSTRAINT DF_Productos_Fecha DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_Productos             PRIMARY KEY (ProductoID),
    CONSTRAINT UQ_Productos_Codigo      UNIQUE (Codigo),
    CONSTRAINT FK_Productos_Categorias  FOREIGN KEY (CategoriaID) REFERENCES dbo.Categorias(CategoriaID),
    CONSTRAINT FK_Productos_Proveedores FOREIGN KEY (ProveedorID) REFERENCES dbo.Proveedores(ProveedorID),
    CONSTRAINT CK_Productos_PrecioCompra CHECK (PrecioCompra > 0),
    CONSTRAINT CK_Productos_PrecioVenta  CHECK (PrecioVenta >= PrecioCompra),
    CONSTRAINT CK_Productos_Stock        CHECK (Stock >= 0),
    CONSTRAINT CK_Productos_StockMinimo  CHECK (StockMinimo >= 0)
);
GO

/* ---------------------------------------------------------------------
   4. Clientes
   --------------------------------------------------------------------- */
CREATE TABLE dbo.Clientes (
    ClienteID      INT IDENTITY(1,1) NOT NULL,
    Cedula         VARCHAR(20)       NOT NULL,
    Nombres        NVARCHAR(60)      NOT NULL,
    Apellidos      NVARCHAR(60)      NOT NULL,
    Email          VARCHAR(100)      NOT NULL,
    Telefono       VARCHAR(15)       NULL,
    Ciudad         NVARCHAR(50)      NOT NULL,
    TipoCliente    VARCHAR(10)       NOT NULL CONSTRAINT DF_Clientes_Tipo DEFAULT ('Regular'),
    FechaRegistro  DATE              NOT NULL CONSTRAINT DF_Clientes_Fecha DEFAULT (CAST(GETDATE() AS DATE)),
    CONSTRAINT PK_Clientes        PRIMARY KEY (ClienteID),
    CONSTRAINT UQ_Clientes_Cedula UNIQUE (Cedula),
    CONSTRAINT UQ_Clientes_Email  UNIQUE (Email),
    CONSTRAINT CK_Clientes_Tipo   CHECK (TipoCliente IN ('Regular','Frecuente','VIP')),
    CONSTRAINT CK_Clientes_Email  CHECK (Email LIKE '%_@_%._%')
);
GO

/* ---------------------------------------------------------------------
   5. Empleados
   --------------------------------------------------------------------- */
CREATE TABLE dbo.Empleados (
    EmpleadoID         INT IDENTITY(1,1) NOT NULL,
    Cedula             VARCHAR(20)       NOT NULL,
    Nombres            NVARCHAR(60)      NOT NULL,
    Apellidos          NVARCHAR(60)      NOT NULL,
    Cargo              VARCHAR(20)       NOT NULL,
    Salario            DECIMAL(10,2)     NOT NULL,
    Email              VARCHAR(100)      NOT NULL,
    FechaContratacion  DATE              NOT NULL,
    Activo             BIT               NOT NULL CONSTRAINT DF_Empleados_Activo DEFAULT (1),
    CONSTRAINT PK_Empleados         PRIMARY KEY (EmpleadoID),
    CONSTRAINT UQ_Empleados_Cedula  UNIQUE (Cedula),
    CONSTRAINT UQ_Empleados_Email   UNIQUE (Email),
    CONSTRAINT CK_Empleados_Cargo   CHECK (Cargo IN ('Cajero','Vendedor','Bodeguero','Supervisor','Gerente')),
    CONSTRAINT CK_Empleados_Salario CHECK (Salario > 0)
);
GO

/* ---------------------------------------------------------------------
   6. Ventas (encabezado de factura)
   --------------------------------------------------------------------- */
CREATE TABLE dbo.Ventas (
    VentaID        INT IDENTITY(1,1) NOT NULL,
    NumeroFactura  VARCHAR(20)       NOT NULL,
    ClienteID      INT               NOT NULL,
    EmpleadoID     INT               NOT NULL,
    FechaVenta     DATETIME2(0)      NOT NULL CONSTRAINT DF_Ventas_Fecha DEFAULT (SYSDATETIME()),
    MetodoPago     VARCHAR(15)       NOT NULL,
    Estado         VARCHAR(12)       NOT NULL CONSTRAINT DF_Ventas_Estado DEFAULT ('Completada'),
    Total          DECIMAL(12,2)     NOT NULL CONSTRAINT DF_Ventas_Total DEFAULT (0),
    CONSTRAINT PK_Ventas            PRIMARY KEY (VentaID),
    CONSTRAINT UQ_Ventas_Factura    UNIQUE (NumeroFactura),
    CONSTRAINT FK_Ventas_Clientes   FOREIGN KEY (ClienteID)  REFERENCES dbo.Clientes(ClienteID),
    CONSTRAINT FK_Ventas_Empleados  FOREIGN KEY (EmpleadoID) REFERENCES dbo.Empleados(EmpleadoID),
    CONSTRAINT CK_Ventas_MetodoPago CHECK (MetodoPago IN ('Efectivo','Tarjeta','Transferencia')),
    CONSTRAINT CK_Ventas_Estado     CHECK (Estado IN ('Completada','Anulada')),
    CONSTRAINT CK_Ventas_Total      CHECK (Total >= 0)
);
GO

/* ---------------------------------------------------------------------
   7. DetalleVentas
   --------------------------------------------------------------------- */
CREATE TABLE dbo.DetalleVentas (
    DetalleVentaID  INT IDENTITY(1,1) NOT NULL,
    VentaID         INT               NOT NULL,
    ProductoID      INT               NOT NULL,
    Cantidad        INT               NOT NULL,
    PrecioUnitario  DECIMAL(10,2)     NOT NULL,
    Descuento       DECIMAL(5,2)      NOT NULL CONSTRAINT DF_DetalleVentas_Desc DEFAULT (0),
    Subtotal        AS (CAST(Cantidad * PrecioUnitario * (1 - Descuento / 100.0) AS DECIMAL(12,2))) PERSISTED,
    CONSTRAINT PK_DetalleVentas            PRIMARY KEY (DetalleVentaID),
    CONSTRAINT FK_DetalleVentas_Ventas     FOREIGN KEY (VentaID)    REFERENCES dbo.Ventas(VentaID),
    CONSTRAINT FK_DetalleVentas_Productos  FOREIGN KEY (ProductoID) REFERENCES dbo.Productos(ProductoID),
    CONSTRAINT UQ_DetalleVentas_VentaProd  UNIQUE (VentaID, ProductoID),
    CONSTRAINT CK_DetalleVentas_Cantidad   CHECK (Cantidad > 0),
    CONSTRAINT CK_DetalleVentas_Precio     CHECK (PrecioUnitario > 0),
    CONSTRAINT CK_DetalleVentas_Descuento  CHECK (Descuento BETWEEN 0 AND 50)
);
GO

/* ---------------------------------------------------------------------
   8. Compras (órdenes a proveedores)
   --------------------------------------------------------------------- */
CREATE TABLE dbo.Compras (
    CompraID       INT IDENTITY(1,1) NOT NULL,
    NumeroOrden    VARCHAR(20)       NOT NULL,
    ProveedorID    INT               NOT NULL,
    EmpleadoID     INT               NOT NULL,
    FechaCompra    DATETIME2(0)      NOT NULL CONSTRAINT DF_Compras_Fecha DEFAULT (SYSDATETIME()),
    Estado         VARCHAR(12)       NOT NULL CONSTRAINT DF_Compras_Estado DEFAULT ('Pendiente'),
    Total          DECIMAL(12,2)     NOT NULL CONSTRAINT DF_Compras_Total DEFAULT (0),
    CONSTRAINT PK_Compras              PRIMARY KEY (CompraID),
    CONSTRAINT UQ_Compras_Orden        UNIQUE (NumeroOrden),
    CONSTRAINT FK_Compras_Proveedores  FOREIGN KEY (ProveedorID) REFERENCES dbo.Proveedores(ProveedorID),
    CONSTRAINT FK_Compras_Empleados    FOREIGN KEY (EmpleadoID)  REFERENCES dbo.Empleados(EmpleadoID),
    CONSTRAINT CK_Compras_Estado       CHECK (Estado IN ('Pendiente','Recibida','Cancelada')),
    CONSTRAINT CK_Compras_Total        CHECK (Total >= 0)
);
GO

/* ---------------------------------------------------------------------
   9. DetalleCompras
   --------------------------------------------------------------------- */
CREATE TABLE dbo.DetalleCompras (
    DetalleCompraID  INT IDENTITY(1,1) NOT NULL,
    CompraID         INT               NOT NULL,
    ProductoID       INT               NOT NULL,
    Cantidad         INT               NOT NULL,
    CostoUnitario    DECIMAL(10,2)     NOT NULL,
    CONSTRAINT PK_DetalleCompras            PRIMARY KEY (DetalleCompraID),
    CONSTRAINT FK_DetalleCompras_Compras    FOREIGN KEY (CompraID)   REFERENCES dbo.Compras(CompraID),
    CONSTRAINT FK_DetalleCompras_Productos  FOREIGN KEY (ProductoID) REFERENCES dbo.Productos(ProductoID),
    CONSTRAINT UQ_DetalleCompras_CompraProd UNIQUE (CompraID, ProductoID),
    CONSTRAINT CK_DetalleCompras_Cantidad   CHECK (Cantidad > 0),
    CONSTRAINT CK_DetalleCompras_Costo      CHECK (CostoUnitario > 0)
);
GO

/* ---------------------------------------------------------------------
   10. AuditoriaProductos (la llena el trigger de auditoría)
   --------------------------------------------------------------------- */
CREATE TABLE dbo.AuditoriaProductos (
    AuditoriaID        BIGINT IDENTITY(1,1) NOT NULL,
    ProductoID         INT               NOT NULL,
    Operacion          VARCHAR(10)       NOT NULL,
    PrecioVentaAntes   DECIMAL(10,2)     NULL,
    PrecioVentaDespues DECIMAL(10,2)     NULL,
    StockAntes         INT               NULL,
    StockDespues       INT               NULL,
    Usuario            NVARCHAR(128)     NOT NULL CONSTRAINT DF_Auditoria_Usuario DEFAULT (SUSER_SNAME()),
    Equipo             NVARCHAR(128)     NULL     CONSTRAINT DF_Auditoria_Equipo  DEFAULT (HOST_NAME()),
    Fecha              DATETIME2(3)      NOT NULL CONSTRAINT DF_Auditoria_Fecha   DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_AuditoriaProductos PRIMARY KEY (AuditoriaID),
    CONSTRAINT CK_Auditoria_Operacion CHECK (Operacion IN ('INSERT','UPDATE','DELETE'))
);
GO

/* ---------------------------------------------------------------------
   ÍNDICES ADICIONALES (además de las PK y UNIQUE)
   --------------------------------------------------------------------- */
-- Búsqueda de productos por categoría (catálogo, reportes)
CREATE NONCLUSTERED INDEX IX_Productos_CategoriaID
    ON dbo.Productos (CategoriaID) INCLUDE (Nombre, PrecioVenta, Stock);

-- Historial de compras de un cliente
CREATE NONCLUSTERED INDEX IX_Ventas_ClienteID
    ON dbo.Ventas (ClienteID, FechaVenta);

-- Ventas por producto (reportes de productos más vendidos)
CREATE NONCLUSTERED INDEX IX_DetalleCompras_ProductoID
    ON dbo.DetalleCompras (ProductoID);

-- Consulta de auditoría por producto
CREATE NONCLUSTERED INDEX IX_Auditoria_ProductoID
    ON dbo.AuditoriaProductos (ProductoID, Fecha);
GO

/* NOTA (Versión 1.0): intencionalmente NO existe índice sobre
   Ventas.FechaVenta ni sobre DetalleVentas.ProductoID.
   Esto se analiza y corrige en 08_Optimizacion (Versión 2.0). */

PRINT 'Base de datos TiendaG5 creada correctamente (Versión 1.0).';
GO
