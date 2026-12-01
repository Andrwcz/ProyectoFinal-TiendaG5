/* =====================================================================
   Concurrencia - SESIÓN B (bloqueada)
   Abrir en OTRA ventana nueva de SSMS y ejecutar mientras la Sesión A
   tiene la transacción abierta.
   ---------------------------------------------------------------------
   Escenario: el gerente intenta cambiar el precio del mismo producto.
   La consulta se queda "Executing..." porque necesita un bloqueo X
   sobre la misma fila que la Sesión A tiene bloqueada.
   ===================================================================== */
USE TiendaG5;
GO
SELECT @@SPID AS MiSesion_B;   -- anotar este número

UPDATE dbo.Productos
   SET PrecioVenta = PrecioVenta + 1
 WHERE Codigo = 'P0001';        -- ⏳ queda BLOQUEADA

SELECT Codigo, Stock, PrecioVenta FROM dbo.Productos WHERE Codigo = 'P0001';
-- Este SELECT solo aparece cuando la Sesión A hace COMMIT/ROLLBACK.
