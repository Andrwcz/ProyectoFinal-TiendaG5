# CHANGELOG — TiendaG5 (Grupo 5)

Formato basado en *Keep a Changelog*. Versiones: `v1.0` (base funcional) y `v2.0` (base administrada y optimizada).

## [2.0.0] — Base de datos administrada y optimizada
### Agregado
- **Documentación:** consultas al catálogo (tablas, columnas, tipos, claves, relaciones, vistas, funciones, procedimientos, triggers, índices), diccionario de objetos guardado como `MS_Description`, diccionario de datos, comparación v1.0/v2.0 y guía de defensa.
- **Optimización:** índices `IX_DetalleVentas_ProductoID` e `IX_Ventas_FechaVenta`, mantenimiento de índices, estadísticas FULLSCAN, procedimiento `sp_HistorialProducto` con filtro SARGable; mediciones ANTES/DESPUÉS.
- **Monitoreo:** línea base con DMVs (sesiones, solicitudes, duración, I/O, bloqueos, esperas, contadores), prueba de concurrencia con 3 sesiones y sesión de Extended Events `XE_TiendaG5`.
- **Automatización:** Database Mail (perfil `PerfilTiendaG5`, operador `OperadorDBA`), `sp_AlertaStockBajo`, Job `TiendaG5 - Mantenimiento Nocturno` (3 pasos, horario diario, notificación de fallo) y diagnóstico de fallo con Job History.
- **Interoperabilidad:** base `CentralG5`, servidor vinculado `LS_CENTRAL` con `login_enlace`, sinónimo `syn_PreciosCentral`.
- **Respaldo:** modelo FULL, respaldos completo y de log con CHECKSUM, simulación de error humano y restauración con STOPAT, estrategia documentada.
- **Objetos programables:** `fn_EstadoStock`, `vw_InventarioEstado`, `sp_ConsultarVentas`, `sp_RegistrarVenta`, `trg_DetalleVentas_Stock`, `trg_Productos_Auditoria`.
- **Seguridad:** modo mixto, `login_cajero`/`login_analista`, `usr_cajero`/`usr_analista`, `rol_ventas`/`rol_reportes`, permisos por objeto y por columna, pruebas permitido vs. denegado.

## [1.0.0] — Base de datos funcional
### Agregado
- Base `TiendaG5` con 10 tablas, 10 claves foráneas, 20 restricciones CHECK, 12 UNIQUE, valores DEFAULT y 4 índices adicionales.
- Script de carga que genera 2,660 registros de prueba.
- Script de verificación y marca de versión (propiedad extendida `Version`).
