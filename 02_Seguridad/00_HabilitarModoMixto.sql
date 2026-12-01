/* =====================================================================
   Script 00 (Seguridad): Habilitar autenticación mixta
   Los logins de SQL Server (usuario + contraseña) solo funcionan si la
   instancia acepta "SQL Server and Windows Authentication mode".
   ---------------------------------------------------------------------
   Opción A (gráfica): SSMS > clic derecho en la instancia > Properties >
     Security > "SQL Server and Windows Authentication mode" > OK.
   Opción B (script): ejecutar lo siguiente como administrador.
   En ambos casos HAY QUE REINICIAR el servicio de SQL Server
   (SSMS > clic derecho en la instancia > Restart).
   ===================================================================== */
USE master;
GO

-- 1 = solo Windows | 2 = mixto (Windows + SQL Server)
EXEC xp_instance_regwrite
     N'HKEY_LOCAL_MACHINE',
     N'Software\Microsoft\MSSQLServer\MSSQLServer',
     N'LoginMode',
     REG_DWORD,
     2;
GO

-- Verificación (después de reiniciar): 0 = mixto, 1 = solo Windows
SELECT SERVERPROPERTY('IsIntegratedSecurityOnly') AS SoloWindows;
GO
