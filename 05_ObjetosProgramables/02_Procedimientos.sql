/* =====================================================================
   Objetos programables 02: Procedimientos almacenados
   ---------------------------------------------------------------------
   sp_ConsultarVentas  -> consulta parametrizada (reporte de ventas)
   sp_RegistrarVenta   -> modificación de información con validaciones
                          (transacción + TRY/CATCH)
   ===================================================================== */
USE TiendaG5;
GO

/* ---------------------------------------------------------------------
   1. sp_ConsultarVentas
      Reporte de ventas por rango de fechas, con filtros opcionales de
      empleado y categoría. Parámetros NULL = sin filtro.
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_ConsultarVentas
    @FechaInicio  DATE,
    @FechaFin     DATE,
    @EmpleadoID   INT = NULL,
    @CategoriaID  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @FechaInicio IS NULL OR @FechaFin IS NULL
    BEGIN
        RAISERROR('Debe indicar @FechaInicio y @FechaFin.', 16, 1);
        RETURN;
    END;

    IF @FechaInicio > @FechaFin
    BEGIN
        RAISERROR('La fecha inicial no puede ser mayor que la fecha final.', 16, 1);
        RETURN;
    END;

    -- Rango semiabierto [inicio, fin + 1 día): aprovecha índices (consulta SARGable)
    DECLARE @Desde DATETIME2(0) = @FechaInicio,
            @Hasta DATETIME2(0) = DATEADD(DAY, 1, CAST(@FechaFin AS DATETIME2(0)));

    -- Detalle
    SELECT v.NumeroFactura,
           v.FechaVenta,
           CONCAT(cl.Nombres, N' ', cl.Apellidos) AS Cliente,
           CONCAT(e.Nombres,  N' ', e.Apellidos)  AS Empleado,
           c.Nombre                                AS Categoria,
           p.Nombre                                AS Producto,
           dv.Cantidad,
           dv.PrecioUnitario,
           dv.Descuento,
           dv.Subtotal
    FROM dbo.Ventas        v
    JOIN dbo.DetalleVentas dv ON dv.VentaID     = v.VentaID
    JOIN dbo.Productos     p  ON p.ProductoID   = dv.ProductoID
    JOIN dbo.Categorias    c  ON c.CategoriaID  = p.CategoriaID
    JOIN dbo.Clientes      cl ON cl.ClienteID   = v.ClienteID
    JOIN dbo.Empleados     e  ON e.EmpleadoID   = v.EmpleadoID
    WHERE v.FechaVenta >= @Desde
      AND v.FechaVenta <  @Hasta
      AND v.Estado = 'Completada'
      AND (@EmpleadoID  IS NULL OR v.EmpleadoID  = @EmpleadoID)
      AND (@CategoriaID IS NULL OR p.CategoriaID = @CategoriaID)
    ORDER BY v.FechaVenta
    OPTION (RECOMPILE);   -- plan adecuado según los filtros que vengan

    -- Resumen
    SELECT COUNT(DISTINCT v.VentaID) AS Facturas,
           SUM(dv.Cantidad)          AS Unidades,
           SUM(dv.Subtotal)          AS MontoTotal
    FROM dbo.Ventas        v
    JOIN dbo.DetalleVentas dv ON dv.VentaID   = v.VentaID
    JOIN dbo.Productos     p  ON p.ProductoID = dv.ProductoID
    WHERE v.FechaVenta >= @Desde
      AND v.FechaVenta <  @Hasta
      AND v.Estado = 'Completada'
      AND (@EmpleadoID  IS NULL OR v.EmpleadoID  = @EmpleadoID)
      AND (@CategoriaID IS NULL OR p.CategoriaID = @CategoriaID)
    OPTION (RECOMPILE);
END;
GO

/* ---------------------------------------------------------------------
   2. sp_RegistrarVenta
      Registra una factura completa. El detalle llega en JSON:
        '[{"ProductoID":1,"Cantidad":2},{"ProductoID":5,"Cantidad":1,"Descuento":10}]'
      Validaciones:
        - cliente existe
        - empleado existe, está activo y es Cajero/Vendedor/Supervisor
        - método de pago válido
        - detalle no vacío, cantidades > 0, sin productos repetidos
        - productos existen y están activos
        - stock suficiente
      El trigger trg_DetalleVentas_Stock descuenta el inventario y
      recalcula el total de la factura.
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_RegistrarVenta
    @ClienteID   INT,
    @EmpleadoID  INT,
    @MetodoPago  VARCHAR(15),
    @Detalle     NVARCHAR(MAX),
    @VentaID     INT          = NULL OUTPUT,
    @Factura     VARCHAR(20)  = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    /* ---------- Validaciones previas (sin transacción) ---------- */
    IF NOT EXISTS (SELECT 1 FROM dbo.Clientes WHERE ClienteID = @ClienteID)
        THROW 50001, 'El cliente indicado no existe.', 1;

    IF NOT EXISTS (SELECT 1 FROM dbo.Empleados
                   WHERE EmpleadoID = @EmpleadoID AND Activo = 1
                     AND Cargo IN ('Cajero','Vendedor','Supervisor'))
        THROW 50002, 'El empleado no existe, está inactivo o su cargo no le permite vender.', 1;

    IF @MetodoPago NOT IN ('Efectivo','Tarjeta','Transferencia') OR @MetodoPago IS NULL
        THROW 50003, 'Método de pago inválido. Use Efectivo, Tarjeta o Transferencia.', 1;

    IF @Detalle IS NULL OR ISJSON(@Detalle) = 0
        THROW 50004, 'El detalle debe ser un JSON válido.', 1;

    DECLARE @Lineas TABLE (
        ProductoID INT PRIMARY KEY,         -- PK impide productos repetidos
        Cantidad   INT NOT NULL,
        Descuento  DECIMAL(5,2) NOT NULL
    );

    BEGIN TRY
        INSERT INTO @Lineas (ProductoID, Cantidad, Descuento)
        SELECT ProductoID, Cantidad, ISNULL(Descuento, 0)
        FROM OPENJSON(@Detalle)
        WITH (ProductoID INT '$.ProductoID',
              Cantidad   INT '$.Cantidad',
              Descuento  DECIMAL(5,2) '$.Descuento');
    END TRY
    BEGIN CATCH
        THROW 50005, 'El detalle contiene productos repetidos o datos inválidos.', 1;
    END CATCH;

    IF NOT EXISTS (SELECT 1 FROM @Lineas)
        THROW 50006, 'La venta debe tener al menos un producto.', 1;

    IF EXISTS (SELECT 1 FROM @Lineas WHERE ProductoID IS NULL OR Cantidad IS NULL OR Cantidad <= 0)
        THROW 50007, 'Todas las líneas deben tener ProductoID y Cantidad mayor que cero.', 1;

    IF EXISTS (SELECT 1 FROM @Lineas WHERE Descuento < 0 OR Descuento > 50)
        THROW 50008, 'El descuento debe estar entre 0 y 50 por ciento.', 1;

    IF EXISTS (SELECT 1 FROM @Lineas l
               LEFT JOIN dbo.Productos p ON p.ProductoID = l.ProductoID AND p.Activo = 1
               WHERE p.ProductoID IS NULL)
        THROW 50009, 'Uno o más productos no existen o están inactivos.', 1;

    /* ---------- Transacción ---------- */
    BEGIN TRY
        BEGIN TRANSACTION;

        -- Validar stock bloqueando las filas de producto (evita sobreventa concurrente)
        IF EXISTS (SELECT 1
                   FROM @Lineas l
                   JOIN dbo.Productos p WITH (UPDLOCK, ROWLOCK) ON p.ProductoID = l.ProductoID
                   WHERE p.Stock < l.Cantidad)
            THROW 50010, 'Stock insuficiente para uno o más productos.', 1;

        -- Número de factura consecutivo (bloqueo para evitar duplicados)
        DECLARE @Siguiente INT;
        SELECT @Siguiente = ISNULL(MAX(TRY_CAST(SUBSTRING(NumeroFactura, 3, 18) AS INT)), 0) + 1
        FROM dbo.Ventas WITH (UPDLOCK, HOLDLOCK)
        WHERE NumeroFactura LIKE 'F-[0-9]%';

        SET @Factura = CONCAT('F-', RIGHT(CONCAT('000000', @Siguiente), 6));

        INSERT INTO dbo.Ventas (NumeroFactura, ClienteID, EmpleadoID, FechaVenta, MetodoPago, Estado, Total)
        VALUES (@Factura, @ClienteID, @EmpleadoID, SYSDATETIME(), @MetodoPago, 'Completada', 0);

        SET @VentaID = SCOPE_IDENTITY();

        -- Inserción multi-fila: el trigger descuenta stock y calcula el total
        INSERT INTO dbo.DetalleVentas (VentaID, ProductoID, Cantidad, PrecioUnitario, Descuento)
        SELECT @VentaID, l.ProductoID, l.Cantidad, p.PrecioVenta, l.Descuento
        FROM @Lineas l
        JOIN dbo.Productos p ON p.ProductoID = l.ProductoID;

        COMMIT TRANSACTION;

        SELECT v.VentaID, v.NumeroFactura, v.FechaVenta, v.Total
        FROM dbo.Ventas v WHERE v.VentaID = @VentaID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;   -- relanza el error original al cliente
    END CATCH;
END;
GO
