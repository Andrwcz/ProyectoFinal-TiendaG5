/* =====================================================================
   Concurrencia - SESIÓN A (bloqueadora)
   Abrir en una VENTANA NUEVA de SSMS (Ctrl+N) y ejecutar.
   ---------------------------------------------------------------------
   Escenario real: el bodeguero empieza a ajustar el inventario del
   producto P0001 dentro de una transacción y se va a almorzar sin
   confirmarla (COMMIT). Mantiene un bloqueo exclusivo (X) sobre la fila.
   ===================================================================== */
USE TiendaG5;
GO
SELECT @@SPID AS MiSesion_A;   -- anotar este número

BEGIN TRANSACTION;

    UPDATE dbo.Productos
       SET Stock = Stock + 10           -- ajuste de inventario
     WHERE Codigo = 'P0001';

    SELECT @@TRANCOUNT AS TransaccionesAbiertas;   -- 1 = sigue abierta

-- ⚠ NO ejecutar todavía. Primero ir a la Sesión B y luego al diagnóstico.
-- Para liberar el bloqueo (después de explicar la causa):
-- COMMIT TRANSACTION;      -- o ROLLBACK TRANSACTION;
