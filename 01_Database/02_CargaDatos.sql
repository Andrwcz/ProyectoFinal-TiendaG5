/* =====================================================================
   Script 02: Carga de datos de prueba (VERSIÓN 1.0)
   Genera ~2,660 registros mediante script (sin inserción manual):
     Categorias 8 | Proveedores 20 | Productos 200 | Clientes 300
     Empleados 12 | Ventas 600 | DetalleVentas 1,200
     Compras 80   | DetalleCompras 240
   Ejecutar DESPUÉS de 01_CrearBaseDatos.sql y ANTES de crear triggers.
   Nota: los valores aleatorios se materializan primero en tablas
   temporales (#Rnd...) porque NEWID() dentro de CHOOSE/CASE se evalúa
   varias veces y podría devolver NULL.
   ===================================================================== */
USE TiendaG5;
GO
SET NOCOUNT ON;
GO

/* ---------- Tabla auxiliar de números 1..2000 ---------- */
IF OBJECT_ID('tempdb..#N') IS NOT NULL DROP TABLE #N;
SELECT TOP (2000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
INTO #N
FROM sys.all_objects a CROSS JOIN sys.all_objects b;

/* ---------- Listas de valores para combinar ---------- */
IF OBJECT_ID('tempdb..#Nombres') IS NOT NULL DROP TABLE #Nombres;
CREATE TABLE #Nombres (i INT PRIMARY KEY, v NVARCHAR(30));
INSERT INTO #Nombres VALUES
 (1,N'José'),(2,N'María'),(3,N'Carlos'),(4,N'Ana'),(5,N'Luis'),(6,N'Sofía'),(7,N'Jorge'),
 (8,N'Valeria'),(9,N'Miguel'),(10,N'Camila'),(11,N'Andrés'),(12,N'Daniela'),(13,N'Pedro'),
 (14,N'Gabriela'),(15,N'Ricardo'),(16,N'Fernanda'),(17,N'Javier'),(18,N'Lucía'),(19,N'Diego'),(20,N'Isabel');

IF OBJECT_ID('tempdb..#Apellidos') IS NOT NULL DROP TABLE #Apellidos;
CREATE TABLE #Apellidos (i INT PRIMARY KEY, v NVARCHAR(30));
INSERT INTO #Apellidos VALUES
 (1,N'López'),(2,N'García'),(3,N'Martínez'),(4,N'Rodríguez'),(5,N'Hernández'),(6,N'Pérez'),
 (7,N'González'),(8,N'Sánchez'),(9,N'Ramírez'),(10,N'Torres'),(11,N'Flores'),(12,N'Rivera'),
 (13,N'Gómez'),(14,N'Díaz'),(15,N'Cruz'),(16,N'Morales'),(17,N'Reyes'),(18,N'Gutiérrez'),
 (19,N'Ortiz'),(20,N'Castillo'),(21,N'Mendoza'),(22,N'Zavala'),(23,N'Centeno');

IF OBJECT_ID('tempdb..#Ciudades') IS NOT NULL DROP TABLE #Ciudades;
CREATE TABLE #Ciudades (i INT PRIMARY KEY, v NVARCHAR(30));
INSERT INTO #Ciudades VALUES
 (1,N'Managua'),(2,N'León'),(3,N'Granada'),(4,N'Masaya'),(5,N'Estelí'),
 (6,N'Matagalpa'),(7,N'Chinandega'),(8,N'Jinotepe'),(9,N'Rivas'),(10,N'Juigalpa');

/* ---------- 1. Categorias (8) ---------- */
INSERT INTO dbo.Categorias (Nombre, Descripcion) VALUES
 (N'Abarrotes',     N'Granos básicos, enlatados y alimentos secos'),
 (N'Bebidas',       N'Gaseosas, jugos, agua y bebidas energéticas'),
 (N'Lácteos',       N'Leche, quesos, yogures y derivados'),
 (N'Limpieza',      N'Detergentes, desinfectantes y artículos de limpieza'),
 (N'Higiene',       N'Cuidado personal e higiene'),
 (N'Snacks',        N'Galletas, boquitas y golosinas'),
 (N'Panadería',     N'Pan, repostería y harinas'),
 (N'Electrónica',   N'Accesorios electrónicos y baterías');

/* ---------- 2. Proveedores (20) ---------- */
INSERT INTO dbo.Proveedores (NombreEmpresa, RUC, Telefono, Email, Ciudad)
SELECT
    CONCAT(N'Distribuidora ', a.v, N' ', CHOOSE((n % 4) + 1, N'S.A.', N'& Cía.', N'Ltda.', N'Comercial')),
    CONCAT('J0310000', RIGHT(CONCAT('0000', n), 4)),
    CONCAT('2', RIGHT(CONCAT('0000000', 2250000 + n * 137), 7)),
    CONCAT('ventas', n, '@proveedor', n, '.com.ni'),
    c.v
FROM #N
JOIN #Apellidos a ON a.i = ((n - 1) % 23) + 1
JOIN #Ciudades  c ON c.i = ((n - 1) % 10) + 1
WHERE n <= 20;

/* ---------- 3. Productos (200) ---------- */
IF OBJECT_ID('tempdb..#BaseProd') IS NOT NULL DROP TABLE #BaseProd;
CREATE TABLE #BaseProd (cat INT, i INT, v NVARCHAR(40));
INSERT INTO #BaseProd VALUES
 (1,1,N'Arroz'),(1,2,N'Frijoles'),(1,3,N'Azúcar'),(1,4,N'Aceite'),(1,5,N'Café'),
 (2,1,N'Gaseosa'),(2,2,N'Jugo de naranja'),(2,3,N'Agua purificada'),(2,4,N'Bebida energética'),(2,5,N'Té frío'),
 (3,1,N'Leche entera'),(3,2,N'Queso seco'),(3,3,N'Yogurt'),(3,4,N'Crema'),(3,5,N'Mantequilla'),
 (4,1,N'Detergente'),(4,2,N'Cloro'),(4,3,N'Desinfectante'),(4,4,N'Lavaplatos'),(4,5,N'Suavizante'),
 (5,1,N'Jabón de baño'),(5,2,N'Shampoo'),(5,3,N'Pasta dental'),(5,4,N'Desodorante'),(5,5,N'Papel higiénico'),
 (6,1,N'Galletas'),(6,2,N'Tortillitas'),(6,3,N'Chocolate'),(6,4,N'Maní'),(6,5,N'Caramelos'),
 (7,1,N'Pan molde'),(7,2,N'Harina'),(7,3,N'Rosquillas'),(7,4,N'Pan dulce'),(7,5,N'Levadura'),
 (8,1,N'Baterías AA'),(8,2,N'Cargador USB'),(8,3,N'Audífonos'),(8,4,N'Cable HDMI'),(8,5,N'Bombillo LED');

IF OBJECT_ID('tempdb..#RndProd') IS NOT NULL DROP TABLE #RndProd;
SELECT n,
       ((n - 1) % 8) + 1                           AS cat,
       (((n - 1) / 8) % 5) + 1                     AS tipo,
       (((n - 1) / 40) % 5) + 1                    AS variante,
       ((n * 7) % 20) + 1                          AS prov,
       CAST(5 + ABS(CHECKSUM(NEWID())) % 3000 / 10.0 AS DECIMAL(10,2)) AS costo,
       ABS(CHECKSUM(NEWID())) % 151                AS stock
INTO #RndProd
FROM #N WHERE n <= 200;

INSERT INTO dbo.Productos (Codigo, Nombre, CategoriaID, ProveedorID, PrecioCompra, PrecioVenta, Stock, StockMinimo)
SELECT
    CONCAT('P', RIGHT(CONCAT('0000', r.n), 4)),
    CONCAT(b.v, N' ', CHOOSE(r.variante, N'Económico', N'Clásico', N'Premium', N'Familiar', N'Mini')),
    r.cat,
    r.prov,
    r.costo,
    CAST(ROUND(r.costo * 1.35, 2) AS DECIMAL(10,2)),
    r.stock,
    CASE WHEN r.cat IN (1,2,3) THEN 20 ELSE 10 END
FROM #RndProd r
JOIN #BaseProd b ON b.cat = r.cat AND b.i = r.tipo;

/* ---------- 4. Clientes (300) ---------- */
INSERT INTO dbo.Clientes (Cedula, Nombres, Apellidos, Email, Telefono, Ciudad, TipoCliente, FechaRegistro)
SELECT
    CONCAT('001-', RIGHT(CONCAT('000000', 100000 + n * 31), 6), '-', RIGHT(CONCAT('0000', n), 4), 'X'),
    nom.v,
    CONCAT(ap1.v, N' ', ap2.v),
    CONCAT('cliente', n, '@correo.com'),
    CONCAT('8', RIGHT(CONCAT('0000000', 1000000 + n * 2311), 7)),
    c.v,
    CASE WHEN n % 10 = 0 THEN 'VIP' WHEN n % 3 = 0 THEN 'Frecuente' ELSE 'Regular' END,
    DATEADD(DAY, -(n * 3 % 900), CAST(GETDATE() AS DATE))
FROM #N
JOIN #Nombres   nom ON nom.i = ((n - 1) % 20) + 1
JOIN #Apellidos ap1 ON ap1.i = ((n - 1) % 23) + 1
JOIN #Apellidos ap2 ON ap2.i = ((n * 7) % 23) + 1
JOIN #Ciudades  c   ON c.i   = ((n * 3) % 10) + 1
WHERE n <= 300;

/* ---------- 5. Empleados (12) ---------- */
INSERT INTO dbo.Empleados (Cedula, Nombres, Apellidos, Cargo, Salario, Email, FechaContratacion) VALUES
 ('001-010190-0001A', N'Andrés',   N'Centeno Zavala', 'Gerente',    45000, 'acenteno@tiendag5.com',  '2020-01-15'),
 ('001-020291-0002B', N'María',    N'López Pérez',    'Supervisor', 30000, 'mlopez@tiendag5.com',    '2021-03-01'),
 ('001-030392-0003C', N'Carlos',   N'Ramírez Cruz',   'Cajero',     15000, 'cramirez@tiendag5.com',  '2022-06-10'),
 ('001-040493-0004D', N'Ana',      N'Torres Díaz',    'Cajero',     15000, 'atorres@tiendag5.com',   '2022-08-20'),
 ('001-050594-0005E', N'Luis',     N'Gómez Rivera',   'Vendedor',   17000, 'lgomez@tiendag5.com',    '2023-01-05'),
 ('001-060695-0006F', N'Sofía',    N'Flores Ortiz',   'Vendedor',   17000, 'sflores@tiendag5.com',   '2023-02-11'),
 ('001-070796-0007G', N'Jorge',    N'Reyes Morales',  'Bodeguero',  14000, 'jreyes@tiendag5.com',    '2023-04-18'),
 ('001-080897-0008H', N'Valeria',  N'Castillo Sánchez','Cajero',    15000, 'vcastillo@tiendag5.com', '2023-07-01'),
 ('001-090998-0009J', N'Miguel',   N'Mendoza García', 'Vendedor',   17000, 'mmendoza@tiendag5.com',  '2024-01-09'),
 ('001-101099-0010K', N'Camila',   N'Hernández Flores','Bodeguero', 14000, 'chernandez@tiendag5.com','2024-03-22'),
 ('001-111100-0011L', N'Diego',    N'Gutiérrez López','Vendedor',   17000, 'dgutierrez@tiendag5.com','2024-09-02'),
 ('001-121201-0012M', N'Isabel',   N'Martínez Reyes', 'Supervisor', 30000, 'imartinez@tiendag5.com', '2025-02-14');

/* ---------- 6. Ventas (600) ---------- */
IF OBJECT_ID('tempdb..#RndVenta') IS NOT NULL DROP TABLE #RndVenta;
SELECT n,
       ABS(CHECKSUM(NEWID())) % 300 + 1       AS cliente,
       ABS(CHECKSUM(NEWID())) % 7 + 1        AS emp,       -- se traduce con CHOOSE al insertar
       ABS(CHECKSUM(NEWID())) % 365           AS dias,
       ABS(CHECKSUM(NEWID())) % 43200         AS segundos,                        -- 12 horas
       ABS(CHECKSUM(NEWID())) % 10            AS pago,
       ABS(CHECKSUM(NEWID())) % 50            AS anulada
INTO #RndVenta
FROM #N WHERE n <= 600;

INSERT INTO dbo.Ventas (NumeroFactura, ClienteID, EmpleadoID, FechaVenta, MetodoPago, Estado)
SELECT
    CONCAT('F-', RIGHT(CONCAT('000000', n), 6)),
    cliente,
    CHOOSE(emp, 3, 4, 5, 6, 8, 9, 11),   -- solo cajeros y vendedores
    DATEADD(SECOND, 28800 + segundos, CAST(DATEADD(DAY, -dias, CAST(GETDATE() AS DATE)) AS DATETIME2(0))),
    CASE WHEN pago < 5 THEN 'Efectivo' WHEN pago < 8 THEN 'Tarjeta' ELSE 'Transferencia' END,
    CASE WHEN anulada = 0 THEN 'Anulada' ELSE 'Completada' END
FROM #RndVenta
ORDER BY dias DESC, segundos;   -- facturas en orden cronológico

/* ---------- 7. DetalleVentas (1,200 = 2 líneas por venta) ---------- */
IF OBJECT_ID('tempdb..#RndDet') IS NOT NULL DROP TABLE #RndDet;
SELECT VentaID,
       ABS(CHECKSUM(NEWID())) % 200 + 1 AS p1,
       ABS(CHECKSUM(NEWID())) % 199     AS k,
       ABS(CHECKSUM(NEWID())) % 5 + 1   AS c1,
       ABS(CHECKSUM(NEWID())) % 5 + 1   AS c2,
       ABS(CHECKSUM(NEWID())) % 10      AS d
INTO #RndDet
FROM dbo.Ventas;

INSERT INTO dbo.DetalleVentas (VentaID, ProductoID, Cantidad, PrecioUnitario, Descuento)
SELECT r.VentaID, p.ProductoID, r.c1, p.PrecioVenta, CASE WHEN r.d = 0 THEN 10 ELSE 0 END
FROM #RndDet r JOIN dbo.Productos p ON p.ProductoID = r.p1
UNION ALL
SELECT r.VentaID, p.ProductoID, r.c2, p.PrecioVenta, 0
FROM #RndDet r JOIN dbo.Productos p ON p.ProductoID = ((r.p1 + r.k) % 200) + 1;   -- nunca igual a p1

UPDATE v SET Total = x.Total
FROM dbo.Ventas v
JOIN (SELECT VentaID, SUM(Subtotal) AS Total FROM dbo.DetalleVentas GROUP BY VentaID) x
  ON x.VentaID = v.VentaID;

/* ---------- 8. Compras (80) ---------- */
IF OBJECT_ID('tempdb..#RndCompra') IS NOT NULL DROP TABLE #RndCompra;
SELECT n,
       ABS(CHECKSUM(NEWID())) % 20 + 1   AS prov,
       ABS(CHECKSUM(NEWID())) % 3 + 1    AS emp,
       ABS(CHECKSUM(NEWID())) % 365      AS dias,
       ABS(CHECKSUM(NEWID())) % 10       AS est
INTO #RndCompra
FROM #N WHERE n <= 80;

INSERT INTO dbo.Compras (NumeroOrden, ProveedorID, EmpleadoID, FechaCompra, Estado)
SELECT CONCAT('OC-', RIGHT(CONCAT('00000', n), 5)),
       prov, CHOOSE(emp, 1, 7, 10),   -- gerente y bodegueros
       DATEADD(HOUR, 9, CAST(DATEADD(DAY, -dias, CAST(GETDATE() AS DATE)) AS DATETIME2(0))),
       CASE WHEN est < 7 THEN 'Recibida' WHEN est < 9 THEN 'Pendiente' ELSE 'Cancelada' END
FROM #RndCompra
ORDER BY dias DESC;

/* ---------- 9. DetalleCompras (240 = 3 líneas por compra) ---------- */
IF OBJECT_ID('tempdb..#RndDC') IS NOT NULL DROP TABLE #RndDC;
SELECT CompraID,
       ABS(CHECKSUM(NEWID())) % 200     AS b,      -- 0..199
       ABS(CHECKSUM(NEWID())) % 99      AS k2,     -- desplazamiento 1..99
       ABS(CHECKSUM(NEWID())) % 99      AS k3,     -- desplazamiento 100..198
       ABS(CHECKSUM(NEWID())) % 50 + 10 AS c1,
       ABS(CHECKSUM(NEWID())) % 50 + 10 AS c2,
       ABS(CHECKSUM(NEWID())) % 50 + 10 AS c3
INTO #RndDC
FROM dbo.Compras;

INSERT INTO dbo.DetalleCompras (CompraID, ProductoID, Cantidad, CostoUnitario)
SELECT r.CompraID, p.ProductoID, x.cant, p.PrecioCompra
FROM #RndDC r
CROSS APPLY (VALUES (r.b + 1,                         r.c1),
                    (((r.b + 1 + r.k2)   % 200) + 1,   r.c2),
                    (((r.b + 100 + r.k3) % 200) + 1,   r.c3)) x(prod, cant)
JOIN dbo.Productos p ON p.ProductoID = x.prod;

UPDATE c SET Total = x.Total
FROM dbo.Compras c
JOIN (SELECT CompraID, SUM(Cantidad * CostoUnitario) AS Total FROM dbo.DetalleCompras GROUP BY CompraID) x
  ON x.CompraID = c.CompraID;
GO

/* ---------- Estadísticas actualizadas tras la carga ---------- */
EXEC sp_updatestats;
GO

/* ---------- Resumen de la carga ---------- */
SELECT 'Categorias'     AS Tabla, COUNT(*) AS Registros FROM dbo.Categorias     UNION ALL
SELECT 'Proveedores',             COUNT(*)              FROM dbo.Proveedores    UNION ALL
SELECT 'Productos',               COUNT(*)              FROM dbo.Productos      UNION ALL
SELECT 'Clientes',                COUNT(*)              FROM dbo.Clientes       UNION ALL
SELECT 'Empleados',               COUNT(*)              FROM dbo.Empleados      UNION ALL
SELECT 'Ventas',                  COUNT(*)              FROM dbo.Ventas         UNION ALL
SELECT 'DetalleVentas',           COUNT(*)              FROM dbo.DetalleVentas  UNION ALL
SELECT 'Compras',                 COUNT(*)              FROM dbo.Compras        UNION ALL
SELECT 'DetalleCompras',          COUNT(*)              FROM dbo.DetalleCompras;
GO
