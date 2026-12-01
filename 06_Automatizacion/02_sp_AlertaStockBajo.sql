/* =====================================================================
   Automatización 02: Procedimiento de alerta de stock bajo
   Database Mail integrado a un proceso REAL del negocio:
   envía por correo (tabla HTML) los productos Agotados / Críticos / Bajos
   usando dbo.fn_EstadoStock. Lo ejecuta el Paso 3 del Job.
   ===================================================================== */
USE TiendaG5;
GO

CREATE OR ALTER PROCEDURE dbo.sp_AlertaStockBajo
    @Destinatarios NVARCHAR(400) = NULL     -- NULL = correo del operador OperadorDBA
AS
BEGIN
    SET NOCOUNT ON;

    IF @Destinatarios IS NULL
        SELECT @Destinatarios = email_address FROM msdb.dbo.sysoperators WHERE name = N'OperadorDBA';

    IF @Destinatarios IS NULL
        THROW 50200, 'No hay destinatarios: configure el operador OperadorDBA.', 1;

    DECLARE @Cantidad INT, @Agotados INT;
    SELECT @Cantidad = COUNT(*),
           @Agotados = SUM(CASE WHEN EstadoStock = 'Agotado' THEN 1 ELSE 0 END)
    FROM dbo.vw_InventarioEstado
    WHERE EstadoStock IN ('Agotado','Crítico','Bajo');

    IF @Cantidad = 0
    BEGIN
        PRINT 'Inventario normal: no se envía alerta.';
        RETURN;
    END;

    -- Filas HTML <tr><td>..</td></tr> generadas con FOR XML PATH (escapa caracteres especiales)
    DECLARE @Filas NVARCHAR(MAX) = CAST((
        SELECT td = Codigo, '', td = Nombre, '', td = Categoria, '',
               td = Stock, '', td = StockMinimo, '', td = EstadoStock, ''
        FROM dbo.vw_InventarioEstado
        WHERE EstadoStock IN ('Agotado','Crítico','Bajo')
        ORDER BY CASE EstadoStock WHEN 'Agotado' THEN 1 WHEN 'Crítico' THEN 2 ELSE 3 END, Stock
        FOR XML PATH('tr'), TYPE) AS NVARCHAR(MAX));

    DECLARE @Html NVARCHAR(MAX) =
        N'<h2>TiendaG5 - Alerta de inventario</h2>'
      + N'<p>Fecha: ' + CONVERT(NVARCHAR(20), SYSDATETIME(), 120)
      + N'<br>Productos por reabastecer: <b>' + CAST(@Cantidad AS NVARCHAR(10))
      + N'</b> (agotados: <b>' + CAST(@Agotados AS NVARCHAR(10)) + N'</b>)</p>'
      + N'<table border="1" cellpadding="4" cellspacing="0" style="border-collapse:collapse;font-family:Arial;font-size:12px">'
      + N'<tr style="background:#1f4e79;color:white"><th>Código</th><th>Producto</th><th>Categoría</th>'
      + N'<th>Stock</th><th>Mínimo</th><th>Estado</th></tr>'
      + @Filas
      + N'</table><p>Mensaje automático del Job "TiendaG5 - Mantenimiento Nocturno".</p>';

    DECLARE @Asunto NVARCHAR(200) =
        CONCAT(N'[TiendaG5] ALERTA: ', @Cantidad, N' productos con stock bajo (', @Agotados, N' agotados)');

    EXEC msdb.dbo.sp_send_dbmail
         @profile_name = N'PerfilTiendaG5',
         @recipients   = @Destinatarios,
         @subject      = @Asunto,
         @body         = @Html,
         @body_format  = 'HTML';

    PRINT CONCAT('Alerta enviada a ', @Destinatarios, ' con ', @Cantidad, ' productos.');
END;
GO

/* Prueba manual */
EXEC dbo.sp_AlertaStockBajo;
GO
