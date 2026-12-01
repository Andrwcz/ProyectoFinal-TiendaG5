# Diccionario de datos — TiendaG5

> Generado a partir del catálogo del sistema (`01_Documentacion_Catalogo.sql`). Dominio: tienda de abarrotes y artículos de consumo (Grupo 5).

## Diagrama de relaciones

```
Categorias 1───* Productos *───1 Proveedores
                   │  │              │
                   │  └──* DetalleCompras *───1 Compras *───1 Proveedores
                   │                              │
                   └──* DetalleVentas *───1 Ventas *───1 Clientes
                                                 │
                         Empleados 1─────────────┴───* (Ventas, Compras)

Productos 1───* AuditoriaProductos   (lógica, la llena el trigger)
```

## Diccionario resumido de objetos

| Objeto | Tipo | Propósito |
|---|---|---|
| Categorias | Tabla | Clasificación de los productos |
| Proveedores | Tabla | Empresas que abastecen a la tienda |
| Productos | Tabla | Catálogo principal con precios y existencias |
| Clientes | Tabla | Compradores registrados |
| Empleados | Tabla | Personal de la tienda y su cargo |
| Ventas | Tabla | Encabezado de facturas |
| DetalleVentas | Tabla | Productos vendidos en cada factura |
| Compras | Tabla | Órdenes de compra a proveedores |
| DetalleCompras | Tabla | Productos de cada orden de compra |
| AuditoriaProductos | Tabla | Bitácora de cambios de precio y stock |
| vw_InventarioEstado | Vista | Inventario con estado de stock y valor en bodega |
| fn_EstadoStock | Función | Clasificar existencias (Agotado / Crítico / Bajo / Normal) |
| sp_ConsultarVentas | Procedimiento | Reporte parametrizado de ventas por fechas, empleado y categoría |
| sp_RegistrarVenta | Procedimiento | Registrar una factura con validaciones y transacción |
| sp_AlertaStockBajo | Procedimiento | Enviar por correo los productos por reabastecer |
| sp_HistorialProducto | Procedimiento | Historial de ventas de un producto (consulta optimizada) |
| trg_DetalleVentas_Stock | Trigger | Regla de negocio: valida y descuenta stock, recalcula total |
| trg_Productos_Auditoria | Trigger | Auditoría de inserciones, eliminaciones y cambios de precio/stock |
| syn_PreciosCentral | Sinónimo | Lista de precios oficial en el servidor vinculado `LS_CENTRAL` |
| TiendaG5 - Mantenimiento Nocturno | Job (SQL Agent) | Respaldo + índices/estadísticas + alerta de stock |
| XE_TiendaG5 | Sesión Extended Events | Captura de consultas, errores y esperas por bloqueo |

## Tablas y columnas

### Categorias (8 filas)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| CategoriaID | INT IDENTITY | NOT NULL | PK |
| Nombre | NVARCHAR(60) | NOT NULL | UNIQUE |
| Descripcion | NVARCHAR(200) | NULL | |
| Activa | BIT | NOT NULL | DEFAULT 1 |

### Proveedores (20)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| ProveedorID | INT IDENTITY | NOT NULL | PK |
| NombreEmpresa | NVARCHAR(100) | NOT NULL | |
| RUC | VARCHAR(20) | NOT NULL | UNIQUE |
| Telefono | VARCHAR(15) | NOT NULL | |
| Email | VARCHAR(100) | NOT NULL | UNIQUE, CHECK formato |
| Ciudad | NVARCHAR(50) | NOT NULL | |
| Activo | BIT | NOT NULL | DEFAULT 1 |

### Productos (200)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| ProductoID | INT IDENTITY | NOT NULL | PK |
| Codigo | VARCHAR(20) | NOT NULL | UNIQUE |
| Nombre | NVARCHAR(100) | NOT NULL | |
| CategoriaID | INT | NOT NULL | FK → Categorias |
| ProveedorID | INT | NOT NULL | FK → Proveedores |
| PrecioCompra | DECIMAL(10,2) | NOT NULL | CHECK > 0 |
| PrecioVenta | DECIMAL(10,2) | NOT NULL | CHECK ≥ PrecioCompra |
| Stock | INT | NOT NULL | CHECK ≥ 0, DEFAULT 0 |
| StockMinimo | INT | NOT NULL | CHECK ≥ 0, DEFAULT 5 |
| Activo | BIT | NOT NULL | DEFAULT 1 |
| FechaRegistro | DATETIME2(0) | NOT NULL | DEFAULT SYSDATETIME() |

### Clientes (300)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| ClienteID | INT IDENTITY | NOT NULL | PK |
| Cedula | VARCHAR(20) | NOT NULL | UNIQUE |
| Nombres / Apellidos | NVARCHAR(60) | NOT NULL | |
| Email | VARCHAR(100) | NOT NULL | UNIQUE, CHECK formato |
| Telefono | VARCHAR(15) | NULL | |
| Ciudad | NVARCHAR(50) | NOT NULL | |
| TipoCliente | VARCHAR(10) | NOT NULL | CHECK IN (Regular, Frecuente, VIP) |
| FechaRegistro | DATE | NOT NULL | DEFAULT hoy |

### Empleados (12)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| EmpleadoID | INT IDENTITY | NOT NULL | PK |
| Cedula | VARCHAR(20) | NOT NULL | UNIQUE |
| Nombres / Apellidos | NVARCHAR(60) | NOT NULL | |
| Cargo | VARCHAR(20) | NOT NULL | CHECK IN (Cajero, Vendedor, Bodeguero, Supervisor, Gerente) |
| Salario | DECIMAL(10,2) | NOT NULL | CHECK > 0 (columna protegida por permisos) |
| Email | VARCHAR(100) | NOT NULL | UNIQUE |
| FechaContratacion | DATE | NOT NULL | |
| Activo | BIT | NOT NULL | DEFAULT 1 |

### Ventas (600)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| VentaID | INT IDENTITY | NOT NULL | PK |
| NumeroFactura | VARCHAR(20) | NOT NULL | UNIQUE |
| ClienteID | INT | NOT NULL | FK → Clientes |
| EmpleadoID | INT | NOT NULL | FK → Empleados |
| FechaVenta | DATETIME2(0) | NOT NULL | DEFAULT SYSDATETIME() |
| MetodoPago | VARCHAR(15) | NOT NULL | CHECK IN (Efectivo, Tarjeta, Transferencia) |
| Estado | VARCHAR(12) | NOT NULL | CHECK IN (Completada, Anulada) |
| Total | DECIMAL(12,2) | NOT NULL | CHECK ≥ 0 (lo mantiene el trigger) |

### DetalleVentas (1,200)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| DetalleVentaID | INT IDENTITY | NOT NULL | PK |
| VentaID | INT | NOT NULL | FK → Ventas; UNIQUE (VentaID, ProductoID) |
| ProductoID | INT | NOT NULL | FK → Productos |
| Cantidad | INT | NOT NULL | CHECK > 0 |
| PrecioUnitario | DECIMAL(10,2) | NOT NULL | CHECK > 0 |
| Descuento | DECIMAL(5,2) | NOT NULL | CHECK 0–50, DEFAULT 0 |
| Subtotal | DECIMAL(12,2) | — | Columna calculada PERSISTED |

### Compras (80)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| CompraID | INT IDENTITY | NOT NULL | PK |
| NumeroOrden | VARCHAR(20) | NOT NULL | UNIQUE |
| ProveedorID | INT | NOT NULL | FK → Proveedores |
| EmpleadoID | INT | NOT NULL | FK → Empleados |
| FechaCompra | DATETIME2(0) | NOT NULL | DEFAULT |
| Estado | VARCHAR(12) | NOT NULL | CHECK IN (Pendiente, Recibida, Cancelada) |
| Total | DECIMAL(12,2) | NOT NULL | CHECK ≥ 0 |

### DetalleCompras (240)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| DetalleCompraID | INT IDENTITY | NOT NULL | PK |
| CompraID | INT | NOT NULL | FK → Compras; UNIQUE (CompraID, ProductoID) |
| ProductoID | INT | NOT NULL | FK → Productos |
| Cantidad | INT | NOT NULL | CHECK > 0 |
| CostoUnitario | DECIMAL(10,2) | NOT NULL | CHECK > 0 |

### AuditoriaProductos (crece con el uso)
| Columna | Tipo | Nulos | Restricciones |
|---|---|---|---|
| AuditoriaID | BIGINT IDENTITY | NOT NULL | PK |
| ProductoID | INT | NOT NULL | |
| Operacion | VARCHAR(10) | NOT NULL | CHECK IN (INSERT, UPDATE, DELETE) |
| PrecioVentaAntes / Despues | DECIMAL(10,2) | NULL | |
| StockAntes / Despues | INT | NULL | |
| Usuario | NVARCHAR(128) | NOT NULL | DEFAULT SUSER_SNAME() |
| Equipo | NVARCHAR(128) | NULL | DEFAULT HOST_NAME() |
| Fecha | DATETIME2(3) | NOT NULL | DEFAULT SYSDATETIME() |

**Total de registros de prueba:** 2,660 (rango exigido: 1,000–3,000).

## Resumen de requisitos de construcción
| Requisito | Exigido | TiendaG5 |
|---|---|---|
| Tablas | 8–10 | 10 |
| Claves foráneas | ≥ 5 | 10 |
| NOT NULL / CHECK / UNIQUE | Sí | Sí (20 CHECK, 12 UNIQUE) |
| Índices adicionales | ≥ 3 | 4 en v1.0 → 6 en v2.0 |
| Registros | 1,000–3,000 | 2,660 |
