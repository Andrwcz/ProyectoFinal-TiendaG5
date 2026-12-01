# Comparación Versión 1.0 vs. Versión 2.0 — TiendaG5

| Área | Versión 1.0 — Base funcional | Versión 2.0 — Administrada y optimizada | Evidencia |
|---|---|---|---|
| Seguridad | Solo el administrador (dbo); cualquiera con acceso puede todo | 2 logins + 2 usuarios + 2 roles, permisos por tabla y por columna, DENY explícitos, venta solo vía procedimiento (mínimo privilegio) | `02_Seguridad/03_Pruebas_Permitido_vs_Denegado.sql` |
| Respaldo | Sin respaldos ni plan | Modelo FULL, respaldo completo + log con CHECKSUM, restauración a un punto en el tiempo probada, RPO 1 h / RTO 30 min | `03_Respaldo/*`, `msdb.dbo.backupset`, `restorehistory` |
| Interoperabilidad | Base aislada | Servidor vinculado `LS_CENTRAL` con login de enlace de solo lectura + sinónimo `syn_PreciosCentral` | `sp_testlinkedserver`, `sys.servers`, `sys.synonyms` |
| Documentación | Solo scripts | Documentación desde el catálogo + diccionario con `MS_Description` dentro de la base | `09_Documentacion/01_Documentacion_Catalogo.sql` |
| Objetos programables | Ninguno | 1 función, 1 vista, 4 procedimientos, 2 triggers multi-fila | `05_ObjetosProgramables/04_Pruebas_Objetos.sql` |
| Integridad de negocio | El stock y el total de factura se mantienen a mano | El trigger valida stock, descuenta inventario y recalcula totales; todo cambio de precio/stock queda auditado | `AuditoriaProductos` |
| Automatización | Procesos manuales | Job de 3 pasos programado a diario, notificación de fallo por correo, alerta de stock bajo por Database Mail | Job History, `sysmail_allitems` |
| Monitoreo | Reactivo | Basado en evidencia: línea base con DMVs, diagnóstico de bloqueos, sesión Extended Events `XE_TiendaG5` | `07_Monitoreo/*` |
| Rendimiento | Consulta original: Clustered Index **Scan**, filtro `YEAR()` no SARGable | Consulta optimizada: Index **Seek**, rango de fechas SARGable, 2 índices de cobertura, estadísticas FULLSCAN | `08_Optimizacion/03_DESPUES_Comparacion.sql` |
| Índices | 4 adicionales | 6 adicionales | `sys.indexes` |
| Versionado | Scripts sueltos | Repositorio Git con commits por área y tags `v1.0` / `v2.0` | `git log --oneline` |

## Resultados de la optimización (medidos el 1 de diciembre de 2026, SQL Server 2025 Enterprise Developer)
| Métrica | ANTES | DESPUÉS | Mejora |
|---|---|---|---|
| Operador principal en DetalleVentas | Clustered Index Scan | Index Seek | — |
| Lecturas lógicas por consulta | 54 | 47 | 13.0 % |
| Tiempo total de 1,000 consultas (ms) | 302 | 63 | 79.1 % |

> Los valores se obtienen del resultado final de `03_DESPUES_Comparacion.sql` (también los muestra `02_Version2_Comparacion.sql`).
