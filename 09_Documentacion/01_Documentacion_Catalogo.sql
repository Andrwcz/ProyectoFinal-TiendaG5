/* =====================================================================
   Documentación 01: Documentación técnica desde el CATÁLOGO del sistema
   Tablas, columnas, tipos, claves, relaciones, vistas, funciones,
   procedimientos, triggers, índices + diccionario resumido de objetos.
   Tip: en SSMS, Results to Grid y luego "Save Results As..." (CSV)
   para anexar a la documentación.
   ===================================================================== */
USE TiendaG5;
GO

/* 1. TABLAS (con cantidad de filas) */
SELECT s.name AS Esquema, t.name AS Tabla, SUM(p.rows) AS Filas, t.create_date AS Creada
FROM sys.tables t
JOIN sys.schemas s    ON s.schema_id = t.schema_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
GROUP BY s.name, t.name, t.create_date
ORDER BY t.name;

/* 2. COLUMNAS y TIPOS DE DATOS */
SELECT t.name AS Tabla, c.column_id AS N, c.name AS Columna,
       ty.name + CASE
           WHEN ty.name IN ('varchar','char','varbinary') THEN '(' + IIF(c.max_length = -1, 'MAX', CAST(c.max_length AS VARCHAR)) + ')'
           WHEN ty.name IN ('nvarchar','nchar')           THEN '(' + IIF(c.max_length = -1, 'MAX', CAST(c.max_length / 2 AS VARCHAR)) + ')'
           WHEN ty.name IN ('decimal','numeric')          THEN '(' + CAST(c.precision AS VARCHAR) + ',' + CAST(c.scale AS VARCHAR) + ')'
           WHEN ty.name IN ('datetime2','time')           THEN '(' + CAST(c.scale AS VARCHAR) + ')'
           ELSE '' END                 AS TipoDato,
       IIF(c.is_nullable = 1, 'NULL', 'NOT NULL') AS Nulos,
       IIF(c.is_identity = 1, 'IDENTITY', '')     AS Identidad,
       IIF(c.is_computed = 1, 'CALCULADA', '')    AS Calculada,
       dc.definition                              AS ValorPorDefecto
FROM sys.columns c
JOIN sys.tables t  ON t.object_id = c.object_id
JOIN sys.types  ty ON ty.user_type_id = c.user_type_id
LEFT JOIN sys.default_constraints dc ON dc.object_id = c.default_object_id
ORDER BY t.name, c.column_id;

/* 3. CLAVES: primarias y únicas */
SELECT t.name AS Tabla, kc.name AS Restriccion, kc.type_desc AS Tipo,
       STRING_AGG(c.name, ', ') WITHIN GROUP (ORDER BY ic.key_ordinal) AS Columnas
FROM sys.key_constraints kc
JOIN sys.tables t         ON t.object_id = kc.parent_object_id
JOIN sys.index_columns ic ON ic.object_id = kc.parent_object_id AND ic.index_id = kc.unique_index_id
JOIN sys.columns c        ON c.object_id = ic.object_id AND c.column_id = ic.column_id
GROUP BY t.name, kc.name, kc.type_desc
ORDER BY t.name, kc.type_desc;

/* 3b. Restricciones CHECK */
SELECT OBJECT_NAME(parent_object_id) AS Tabla, name AS Restriccion, definition AS Regla
FROM sys.check_constraints
ORDER BY Tabla;

/* 4. RELACIONES (claves foráneas) */
SELECT fk.name                                   AS LlaveForanea,
       OBJECT_NAME(fk.parent_object_id)          AS TablaHija,
       pc.name                                   AS ColumnaHija,
       OBJECT_NAME(fk.referenced_object_id)      AS TablaPadre,
       rc.name                                   AS ColumnaPadre,
       fk.delete_referential_action_desc         AS AlEliminar,
       fk.update_referential_action_desc         AS AlActualizar
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
JOIN sys.columns pc ON pc.object_id = fkc.parent_object_id     AND pc.column_id = fkc.parent_column_id
JOIN sys.columns rc ON rc.object_id = fkc.referenced_object_id AND rc.column_id = fkc.referenced_column_id
ORDER BY TablaHija;

/* 5-7. VISTAS, FUNCIONES y PROCEDIMIENTOS (con su definición) */
SELECT o.type_desc AS Tipo, SCHEMA_NAME(o.schema_id) + '.' + o.name AS Objeto,
       o.create_date AS Creado, o.modify_date AS Modificado,
       LEFT(m.definition, 300) AS InicioDefinicion
FROM sys.objects o
JOIN sys.sql_modules m ON m.object_id = o.object_id
WHERE o.type IN ('V','FN','IF','TF','P')
ORDER BY o.type_desc, o.name;

-- Parámetros de funciones y procedimientos
SELECT OBJECT_NAME(p.object_id) AS Objeto, p.parameter_id AS N, p.name AS Parametro,
       TYPE_NAME(p.user_type_id) AS Tipo, IIF(p.is_output = 1, 'OUTPUT', 'IN') AS Direccion
FROM sys.parameters p
JOIN sys.objects o ON o.object_id = p.object_id
WHERE o.type IN ('FN','P') AND o.is_ms_shipped = 0
ORDER BY Objeto, p.parameter_id;

/* 8. TRIGGERS */
SELECT tr.name AS TriggerNombre, OBJECT_NAME(tr.parent_id) AS Tabla,
       IIF(tr.is_instead_of_trigger = 1, 'INSTEAD OF', 'AFTER') AS Momento,
       STRING_AGG(te.type_desc, ', ') AS Eventos,
       IIF(tr.is_disabled = 1, 'Deshabilitado', 'Habilitado') AS Estado
FROM sys.triggers tr
JOIN sys.trigger_events te ON te.object_id = tr.object_id
WHERE tr.parent_class = 1
GROUP BY tr.name, tr.parent_id, tr.is_instead_of_trigger, tr.is_disabled;

/* 9. ÍNDICES */
SELECT t.name AS Tabla, i.name AS Indice, i.type_desc AS Tipo,
       IIF(i.is_primary_key = 1, 'PK', IIF(i.is_unique_constraint = 1, 'UNIQUE', IIF(i.is_unique = 1, 'Único', ''))) AS Clase,
       STRING_AGG(IIF(ic.is_included_column = 0, c.name, NULL), ', ') WITHIN GROUP (ORDER BY ic.key_ordinal) AS ColumnasClave,
       STRING_AGG(IIF(ic.is_included_column = 1, c.name, NULL), ', ')                                      AS ColumnasIncluidas
FROM sys.indexes i
JOIN sys.tables t         ON t.object_id = i.object_id
JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
JOIN sys.columns c        ON c.object_id = ic.object_id AND c.column_id = ic.column_id
WHERE i.index_id > 0
GROUP BY t.name, i.name, i.type_desc, i.is_primary_key, i.is_unique_constraint, i.is_unique
ORDER BY t.name, i.name;

/* 10. Sinónimos */
SELECT name AS Sinonimo, base_object_name AS Destino FROM sys.synonyms;
GO

/* =====================================================================
   11. DICCIONARIO RESUMIDO DE OBJETOS (Objeto | Tipo | Propósito)
   Los propósitos se guardan como propiedad extendida MS_Description,
   así el diccionario vive DENTRO de la base y se consulta del catálogo.
   ===================================================================== */
DECLARE @Desc TABLE (Objeto SYSNAME, Proposito NVARCHAR(300));
INSERT INTO @Desc VALUES
 (N'Categorias',            N'Clasificación de los productos'),
 (N'Proveedores',           N'Empresas que abastecen a la tienda'),
 (N'Productos',             N'Catálogo principal con precios y existencias'),
 (N'Clientes',              N'Compradores registrados'),
 (N'Empleados',             N'Personal de la tienda y su cargo'),
 (N'Ventas',                N'Encabezado de facturas'),
 (N'DetalleVentas',         N'Productos vendidos en cada factura'),
 (N'Compras',               N'Órdenes de compra a proveedores'),
 (N'DetalleCompras',        N'Productos de cada orden de compra'),
 (N'AuditoriaProductos',    N'Bitácora de cambios de precio y stock'),
 (N'vw_InventarioEstado',   N'Inventario con estado de stock y valor en bodega'),
 (N'fn_EstadoStock',        N'Clasificar existencias: Agotado/Crítico/Bajo/Normal'),
 (N'sp_ConsultarVentas',    N'Reporte parametrizado de ventas por fechas, empleado y categoría'),
 (N'sp_RegistrarVenta',     N'Registrar una factura con validaciones y transacción'),
 (N'sp_AlertaStockBajo',    N'Enviar por correo los productos por reabastecer'),
 (N'sp_HistorialProducto',  N'Historial de ventas de un producto (consulta optimizada)'),
 (N'trg_DetalleVentas_Stock', N'Regla de negocio: valida y descuenta stock, recalcula total'),
 (N'trg_Productos_Auditoria', N'Auditoría de inserciones, eliminaciones y cambios de precio/stock'),
 (N'syn_PreciosCentral',    N'Acceso a la lista de precios oficial en el servidor vinculado');

DECLARE @Obj SYSNAME, @Prop NVARCHAR(300), @Tipo NVARCHAR(60), @Padre SYSNAME;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT Objeto, Proposito FROM @Desc;
OPEN cur;
FETCH NEXT FROM cur INTO @Obj, @Prop;
WHILE @@FETCH_STATUS = 0
BEGIN
    SELECT @Tipo = CASE type WHEN 'U' THEN 'TABLE' WHEN 'V' THEN 'VIEW' WHEN 'FN' THEN 'FUNCTION'
                             WHEN 'P' THEN 'PROCEDURE' WHEN 'SN' THEN 'SYNONYM' WHEN 'TR' THEN 'TRIGGER' END,
           @Padre = OBJECT_NAME(parent_object_id)
    FROM sys.objects WHERE name = @Obj AND schema_id = SCHEMA_ID('dbo');

    IF @Tipo IS NOT NULL
    BEGIN
        IF @Tipo = 'TRIGGER'
        BEGIN
            IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('dbo.' + @Obj) AND minor_id = 0 AND name = 'MS_Description')
                EXEC sys.sp_dropextendedproperty @name = N'MS_Description', @level0type = N'SCHEMA', @level0name = N'dbo',
                     @level1type = N'TABLE', @level1name = @Padre, @level2type = N'TRIGGER', @level2name = @Obj;
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = @Prop, @level0type = N'SCHEMA', @level0name = N'dbo',
                 @level1type = N'TABLE', @level1name = @Padre, @level2type = N'TRIGGER', @level2name = @Obj;
        END
        ELSE
        BEGIN
            IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('dbo.' + @Obj) AND minor_id = 0 AND name = 'MS_Description')
                EXEC sys.sp_dropextendedproperty @name = N'MS_Description', @level0type = N'SCHEMA', @level0name = N'dbo',
                     @level1type = @Tipo, @level1name = @Obj;
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = @Prop, @level0type = N'SCHEMA', @level0name = N'dbo',
                 @level1type = @Tipo, @level1name = @Obj;
        END
    END
    SET @Tipo = NULL; SET @Padre = NULL;
    FETCH NEXT FROM cur INTO @Obj, @Prop;
END
CLOSE cur; DEALLOCATE cur;
GO

-- Diccionario resumido (leído del catálogo)
SELECT o.name AS Objeto,
       CASE o.type WHEN 'U' THEN 'Tabla' WHEN 'V' THEN 'Vista' WHEN 'FN' THEN 'Función'
                   WHEN 'P' THEN 'Procedimiento' WHEN 'TR' THEN 'Trigger' WHEN 'SN' THEN 'Sinónimo' END AS Tipo,
       CAST(ep.value AS NVARCHAR(300)) AS Proposito
FROM sys.objects o
LEFT JOIN sys.extended_properties ep ON ep.major_id = o.object_id AND ep.minor_id = 0 AND ep.name = 'MS_Description'
WHERE o.type IN ('U','V','FN','P','TR','SN') AND o.is_ms_shipped = 0
ORDER BY CASE o.type WHEN 'U' THEN 1 WHEN 'V' THEN 2 WHEN 'FN' THEN 3 WHEN 'P' THEN 4 WHEN 'TR' THEN 5 ELSE 6 END, o.name;
GO
