# Guía de la defensa (15–20 minutos)

**Antes de empezar:** SSMS abierto y conectado, SQL Server Agent iniciado, correo de alertas abierto en el teléfono, presentación lista. Tener abiertas en pestañas las ventanas de concurrencia A, B y Diagnóstico.

| Tiempo | Bloque | Qué mostrar | Script |
|---|---|---|---|
| 2 min | Contexto y arquitectura | Dominio (tienda), diagrama de 10 tablas, flujo v1.0 → v2.0 | Presentación + `03_Version1_Verificacion.sql` |
| 3 min | Seguridad, respaldo, interoperabilidad | Cajero vende vía procedimiento ✅ / inserta directo ❌; analista sin Salario ❌. Restauración con STOPAT. `sp_testlinkedserver` + consulta con sinónimo | `02_Seguridad/03_*`, `03_Respaldo/02_*`, `04_Interoperabilidad/02_*` |
| 4 min | Objetos programables y automatización | `sp_RegistrarVenta` (éxito + errores), trigger multi-fila (stock antes/después), auditoría. Job: ejecución manual, historial, fallo provocado y corrección, correo recibido | `05_ObjetosProgramables/04_*`, `06_Automatizacion/04_*` |
| 5 min | Monitoreo, concurrencia, optimización | Línea base. Bloqueo A/B: explicar LCK_M_U/X ANTES de liberar. XEvents. Plan Scan → Seek y tabla de mejora | `07_Monitoreo/*`, `08_Optimizacion/*` |
| 2 min | Comparación v1.0 vs v2.0 | Tabla de comparación generada desde el catálogo | `09_Documentacion/02_Version2_Comparacion.sql` |
| 2–4 min | Preguntas | — | — |

## Respuestas cortas a preguntas probables
- **¿Por qué un sinónimo?** Oculta el nombre de 4 partes; si la central cambia de servidor solo se recrea el sinónimo y ningún procedimiento o reporte se modifica.
- **¿Qué es mínimo privilegio aquí?** El cajero no tiene INSERT en Ventas: solo EXECUTE en `sp_RegistrarVenta`, que valida todo. El analista solo lee y no ve salarios.
- **¿Por qué los triggers soportan varias filas?** Trabajan con `inserted`/`deleted` como conjuntos y agrupan por producto; nunca usan variables escalares de una sola fila.
- **¿Por qué ROLLBACK en el trigger?** Si una línea deja stock negativo se revierte toda la venta: o se registra completa o nada (atomicidad).
- **¿Cómo se ejecuta el procedimiento si el cajero no tiene permiso sobre las tablas?** Encadenamiento de propiedad: el procedimiento y las tablas pertenecen a `dbo`, así que SQL Server no vuelve a revisar permisos dentro del procedimiento.
- **¿Por qué el bloqueo no es un deadlock?** A no espera nada de B; es una espera en una sola dirección que termina cuando A hace COMMIT/ROLLBACK.
- **¿Por qué `YEAR(FechaVenta)` es lento?** Aplicar una función a la columna impide buscar en un índice (no SARGable); el rango `>= inicio AND < fin` sí permite un Seek.
- **¿Por qué la mejora en milisegundos es pequeña?** La base tiene ~2,600 filas. Lo que importa es que las lecturas bajan y el plan pasa a Seek: un Scan crece con la tabla, un Seek casi no.
- **¿Qué pasa si falla el Job?** `@notify_level_email = 2` envía correo al `OperadorDBA`, y el Job History muestra el paso, la hora y el mensaje.
- **¿RPO y RTO?** Pérdida máxima aceptable 1 hora (respaldos de log); recuperación en menos de 30 minutos.

## Reparto sugerido entre integrantes
Cada integrante debe poder ejecutar y explicar cualquier script (el docente puede pedirlo). Reparto para la exposición:
1. Contexto, diseño, versión 1.0 y comparación final.
2. Seguridad, respaldo e interoperabilidad.
3. Objetos programables, Job y Database Mail.
4. Monitoreo, concurrencia, Extended Events y optimización.
