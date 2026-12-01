/* =====================================================================
   Interoperabilidad 02: Sinónimo hacia el objeto remoto
   ---------------------------------------------------------------------
   ¿Por qué un sinónimo?
   - Oculta el nombre de 4 partes (LS_CENTRAL.CentralG5.dbo.ListaPreciosOficial):
     las consultas quedan cortas y legibles: dbo.syn_PreciosCentral.
   - Si la central cambia de servidor, base o nombre de tabla, SOLO se
     recrea el sinónimo; procedimientos, vistas y reportes NO se tocan.
   - Permite dar permisos sobre un nombre local y estable.
   - Facilita pasar de pruebas a producción (mismo código, distinto destino).
   ===================================================================== */
USE TiendaG5;
GO

IF OBJECT_ID(N'dbo.syn_PreciosCentral', N'SN') IS NOT NULL
    DROP SYNONYM dbo.syn_PreciosCentral;
GO
CREATE SYNONYM dbo.syn_PreciosCentral FOR LS_CENTRAL.CentralG5.dbo.ListaPreciosOficial;
GO

-- Uso: comparar precios locales contra la lista oficial remota
SELECT p.Codigo, p.Nombre,
       p.PrecioVenta                     AS PrecioTienda,
       c.PrecioOficial                   AS PrecioCentral,
       c.PrecioOficial - p.PrecioVenta   AS Diferencia
FROM dbo.Productos p
JOIN dbo.syn_PreciosCentral c ON c.Codigo = p.Codigo
WHERE c.PrecioOficial <> p.PrecioVenta
ORDER BY ABS(c.PrecioOficial - p.PrecioVenta) DESC;
GO

-- Documentación del sinónimo en el catálogo
SELECT name AS Sinonimo, base_object_name AS ObjetoReal, create_date
FROM sys.synonyms;
GO

/* Demostración del beneficio: si la central se mueve a otra instancia,
   se actualiza solo esto (ejemplo, NO ejecutar si no existe):
   DROP SYNONYM dbo.syn_PreciosCentral;
   CREATE SYNONYM dbo.syn_PreciosCentral FOR LS_CENTRAL2.CentralG5.dbo.ListaPreciosOficial;
*/
