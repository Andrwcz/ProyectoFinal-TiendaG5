# Proyecto Final — Administración y Gestión de Bases de Datos
**Universidad Americana (UAM) · 2026-2 · SIS0211 · Grupo 5**
**Dominio:** Tienda de abarrotes y artículos de consumo — base de datos `TiendaG5`
**Motor:** SQL Server 2025 Enterprise Developer Edition (probado el 1 de diciembre de 2026) + SQL Server Management Studio (SSMS)

La solución evoluciona de una base funcional (**Versión 1.0**) a una base administrada y optimizada (**Versión 2.0**): seguridad, respaldo, interoperabilidad, documentación, objetos programables, automatización, monitoreo y optimización basada en evidencia.

## Estructura
```
ProyectoFinal/
├── 01_Database/              Creación, carga de datos (2,660 registros) y marca v1.0
├── 02_Seguridad/             Modo mixto, logins, usuarios, roles, permisos, pruebas permitido/denegado
├── 03_Respaldo/              Respaldos, simulación de pérdida y restauración a un punto en el tiempo
├── 04_Interoperabilidad/     Base CentralG5, servidor vinculado LS_CENTRAL, sinónimo
├── 05_ObjetosProgramables/   Función + vista, 2 procedimientos, 2 triggers, pruebas
├── 06_Automatizacion/        Database Mail, alerta de stock, Job de 3 pasos, diagnóstico de fallo
├── 07_Monitoreo/             Línea base con DMVs, concurrencia/bloqueos (3 sesiones), Extended Events
├── 08_Optimizacion/          ANTES → INTERVENCIÓN → DESPUÉS
├── 09_Documentacion/         Catálogo, diccionario, comparación v1.0 vs v2.0, guía de defensa
├── InstalacionSQLServer.md   Cómo instalar SQL Server 2022 Developer + SSMS
├── EjecutarTodo.ps1          Ejecuta los scripts automáticos en orden con sqlcmd
├── README.md
└── CHANGELOG.md
```

## Requisitos
1. SQL Server 2022 o 2025 **Developer** (Express no incluye SQL Server Agent). Ver `InstalacionSQLServer.md`.
2. SSMS 20 o superior.
3. Servicio **SQL Server Agent** iniciado.
4. Autenticación mixta (`02_Seguridad/00_HabilitarModoMixto.sql` + reiniciar el servicio).
5. Una cuenta de Gmail con *contraseña de aplicación* para Database Mail.

## Orden de ejecución
Abrir cada script en SSMS, conectado como administrador (Windows Authentication), y ejecutar con **F5**.

| # | Script | Notas |
|---|---|---|
| 1 | `02_Seguridad/00_HabilitarModoMixto.sql` | Reiniciar el servicio después |
| 2 | `01_Database/01_CrearBaseDatos.sql` | |
| 3 | `01_Database/02_CargaDatos.sql` | |
| 4 | `01_Database/03_Version1_Verificacion.sql` | **Versión 1.0** |
| 5 | `02_Seguridad/01_Logins_Usuarios_Roles.sql` | |
| 6 | `05_ObjetosProgramables/01_Funcion_Vista.sql` | |
| 7 | `05_ObjetosProgramables/02_Procedimientos.sql` | |
| 8 | `05_ObjetosProgramables/03_Triggers.sql` | |
| 9 | `02_Seguridad/02_Permisos_ObjetosProgramables.sql` | |
| 10 | `02_Seguridad/03_Pruebas_Permitido_vs_Denegado.sql` | Demostración |
| 11 | `05_ObjetosProgramables/04_Pruebas_Objetos.sql` | Demostración |
| 12 | `03_Respaldo/01_Respaldos.sql` | |
| 13 | `03_Respaldo/02_Simulacion_Perdida_y_Restauracion.sql` | Una sola ventana |
| 14 | `04_Interoperabilidad/01_BaseCentral_y_LinkedServer.sql` | Requiere modo mixto |
| 15 | `04_Interoperabilidad/02_Sinonimo.sql` | |
| 16 | `06_Automatizacion/01_DatabaseMail.sql` | **Editar los correos `<<< >>>`**; reiniciar el Agent |
| 17 | `06_Automatizacion/02_sp_AlertaStockBajo.sql` | |
| 18 | `06_Automatizacion/03_Job_MantenimientoNocturno.sql` | |
| 19 | `06_Automatizacion/04_Diagnostico_Fallo_Job.sql` | Demostración |
| 20 | `07_Monitoreo/01_Monitoreo_LineaBase.sql` | Guardar resultados |
| 21 | `07_Monitoreo/02..04_Concurrencia_*.sql` | **3 ventanas**: A, luego B, luego Diagnóstico |
| 22 | `07_Monitoreo/05_ExtendedEvents.sql` | |
| 23 | `08_Optimizacion/01_ANTES_Medicion.sql` | Ctrl+M para ver el plan |
| 24 | `08_Optimizacion/02_INTERVENCION.sql` | |
| 25 | `08_Optimizacion/03_DESPUES_Comparacion.sql` | |
| 26 | `09_Documentacion/01_Documentacion_Catalogo.sql` | |
| 27 | `09_Documentacion/02_Version2_Comparacion.sql` | **Versión 2.0** |

Los pasos 2–9, 12, 14–15, 17–18 y 26 también se pueden correr de una vez con `EjecutarTodo.ps1`.

## Credenciales de prueba
| Login | Contraseña | Rol en TiendaG5 |
|---|---|---|
| `login_cajero` | `Cajero#G5_2026` | `rol_ventas` |
| `login_analista` | `Analista#G5_2026` | `rol_reportes` |
| `login_enlace` | `Enlace#G5_2026` | lectura en `CentralG5` (servidor vinculado) |

> Contraseñas solo para el ambiente académico. En producción se guardan fuera del repositorio.

## Versiones
- **v1.0** (tag `v1.0`): base funcional — 10 tablas, 10 FK, 20 CHECK, 12 UNIQUE, 4 índices, 2,660 registros.
- **v2.0** (tag `v2.0`): base administrada y optimizada. Ver `09_Documentacion/Comparacion_V1_V2.md`.
