/* =====================================================================
   Documentación 02: VERSIÓN 2.0 - BASE DE DATOS ADMINISTRADA Y OPTIMIZADA
   Marca formal de la versión final y comparación contra la Versión 1.0
   con evidencia tomada del catálogo y de msdb.
   ===================================================================== */
USE TiendaG5;
GO

EXEC sys.sp_updateextendedproperty @name = N'Version', @value = N'2.0 - Base de datos administrada y optimizada';
GO

SELECT name AS Propiedad, value AS Valor FROM sys.extended_properties WHERE class = 0 AND name = N'Version';

-- Si no se ejecutó 08_Optimizacion en esta sesión del servidor, la tabla de mediciones queda vacía
IF OBJECT_ID('tempdb.dbo.MedicionesOptimizacion') IS NULL
    CREATE TABLE tempdb.dbo.MedicionesOptimizacion (
        Momento VARCHAR(10) NOT NULL, Ejecuciones INT NOT NULL, DuracionTotal_ms INT NOT NULL,
        DuracionProm_ms DECIMAL(10,4) NOT NULL, LecturasPorEjec DECIMAL(10,2) NOT NULL,
        Fecha DATETIME2(0) NOT NULL DEFAULT SYSDATETIME());
GO

/* Comparación por área (valores reales de la instancia) */
SELECT 'Seguridad' AS Area,
       'Solo administrador (dbo)' AS Version_1_0,
       CONCAT((SELECT COUNT(*) FROM sys.database_principals WHERE type = 'R' AND is_fixed_role = 0 AND name LIKE 'rol[_]%'),
              ' roles, ',
              (SELECT COUNT(*) FROM sys.database_principals WHERE type = 'S' AND name LIKE 'usr[_]%'),
              ' usuarios, ',
              (SELECT COUNT(*) FROM sys.database_permissions p JOIN sys.database_principals d ON d.principal_id = p.grantee_principal_id WHERE d.name LIKE 'rol[_]%'),
              ' permisos GRANT/DENY') AS Version_2_0
UNION ALL
SELECT 'Respaldo',
       'Sin respaldos',
       CONCAT((SELECT COUNT(*) FROM msdb.dbo.backupset WHERE database_name = 'TiendaG5'), ' respaldos registrados; ',
              (SELECT COUNT(*) FROM msdb.dbo.restorehistory WHERE destination_database_name = 'TiendaG5'), ' restauraciones probadas')
UNION ALL
SELECT 'Interoperabilidad',
       'Base aislada',
       CONCAT((SELECT COUNT(*) FROM sys.servers WHERE is_linked = 1), ' servidor vinculado + ',
              (SELECT COUNT(*) FROM sys.synonyms), ' sinónimo')
UNION ALL
SELECT 'Objetos programables',
       '0 (solo tablas)',
       CONCAT((SELECT COUNT(*) FROM sys.objects WHERE type = 'FN'), ' función, ',
              (SELECT COUNT(*) FROM sys.views), ' vista, ',
              (SELECT COUNT(*) FROM sys.procedures), ' procedimientos, ',
              (SELECT COUNT(*) FROM sys.triggers WHERE parent_class = 1), ' triggers')
UNION ALL
SELECT 'Automatización',
       'Procesos manuales',
       CONCAT((SELECT COUNT(*) FROM msdb.dbo.sysjobs WHERE name LIKE 'TiendaG5%'), ' Job programado con ',
              (SELECT COUNT(*) FROM msdb.dbo.sysjobsteps s JOIN msdb.dbo.sysjobs j ON j.job_id = s.job_id WHERE j.name LIKE 'TiendaG5%'), ' pasos; ',
              (SELECT COUNT(*) FROM msdb.dbo.sysmail_allitems), ' correos enviados por Database Mail')
UNION ALL
SELECT 'Monitoreo',
       'Reactivo',
       CONCAT('Basado en evidencia: DMVs + sesión XEvents ',
              IIF(EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = 'XE_TiendaG5'), 'XE_TiendaG5', '(no creada)'))
UNION ALL
SELECT 'Rendimiento',
       ISNULL((SELECT CONCAT('Consulta original: ', LecturasPorEjec, ' lecturas/consulta, ', DuracionTotal_ms, ' ms por 1000')
               FROM tempdb.dbo.MedicionesOptimizacion WHERE Momento = 'ANTES'), 'Consulta original (SCAN)'),
       ISNULL((SELECT CONCAT('Consulta optimizada: ', LecturasPorEjec, ' lecturas/consulta, ', DuracionTotal_ms, ' ms por 1000')
               FROM tempdb.dbo.MedicionesOptimizacion WHERE Momento = 'DESPUES'), 'Consulta optimizada (SEEK)')
UNION ALL
SELECT 'Índices',
       '4 adicionales',
       CONCAT((SELECT COUNT(*) FROM sys.indexes i JOIN sys.tables t ON t.object_id = i.object_id
               WHERE i.is_primary_key = 0 AND i.is_unique_constraint = 0 AND i.type > 0), ' adicionales');
GO
