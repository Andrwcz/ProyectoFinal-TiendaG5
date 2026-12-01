/* =====================================================================
   Automatización 01: Configuración de Database Mail
   ---------------------------------------------------------------------
   Se usa una cuenta de Gmail como servidor SMTP.
   ANTES DE EJECUTAR:
     1. En la cuenta de Google: activar verificación en 2 pasos y crear una
        "Contraseña de aplicación" (myaccount.google.com > Seguridad >
        Contraseñas de aplicaciones). Son 16 letras.
     2. Reemplazar los 3 valores marcados con <<< >>> abajo.
   ===================================================================== */
USE master;
GO

/* ---------- 1. Habilitar Database Mail ---------- */
EXEC sp_configure 'show advanced options', 1;  RECONFIGURE;
EXEC sp_configure 'Database Mail XPs', 1;       RECONFIGURE;
GO

USE msdb;
GO

DECLARE @Correo      NVARCHAR(128) = N'<<<tu_correo@gmail.com>>>';
DECLARE @AppPassword NVARCHAR(128) = N'<<<contraseña_de_aplicacion_16_letras>>>';

/* ---------- 2. Cuenta SMTP ---------- */
IF EXISTS (SELECT 1 FROM dbo.sysmail_profile WHERE name = N'PerfilTiendaG5')
    EXEC dbo.sysmail_delete_profile_sp @profile_name = N'PerfilTiendaG5';
IF EXISTS (SELECT 1 FROM dbo.sysmail_account WHERE name = N'CuentaTiendaG5')
    EXEC dbo.sysmail_delete_account_sp @account_name = N'CuentaTiendaG5';

EXEC dbo.sysmail_add_account_sp
     @account_name     = N'CuentaTiendaG5',
     @description      = N'Notificaciones del Proyecto Final - Grupo 5',
     @email_address    = @Correo,
     @display_name     = N'SQL Server - TiendaG5',
     @replyto_address  = @Correo,
     @mailserver_name  = N'smtp.gmail.com',
     @port             = 587,
     @enable_ssl       = 1,
     @username         = @Correo,
     @password         = @AppPassword;

/* ---------- 3. Perfil y asociación ---------- */
EXEC dbo.sysmail_add_profile_sp
     @profile_name = N'PerfilTiendaG5',
     @description  = N'Perfil de alertas de TiendaG5';

EXEC dbo.sysmail_add_profileaccount_sp
     @profile_name    = N'PerfilTiendaG5',
     @account_name    = N'CuentaTiendaG5',
     @sequence_number = 1;

-- Perfil público y predeterminado
EXEC dbo.sysmail_add_principalprofile_sp
     @profile_name   = N'PerfilTiendaG5',
     @principal_name = N'public',
     @is_default     = 1;
GO

/* ---------- 4. Operador (quien recibe las notificaciones del Agent) ---------- */
IF EXISTS (SELECT 1 FROM dbo.sysoperators WHERE name = N'OperadorDBA')
    EXEC dbo.sp_delete_operator @name = N'OperadorDBA';
EXEC dbo.sp_add_operator
     @name          = N'OperadorDBA',
     @enabled       = 1,
     @email_address = N'<<<correo_que_recibe_alertas@gmail.com>>>';
GO

/* ---------- 5. Habilitar el perfil en SQL Server Agent ----------
   (equivale a: SQL Server Agent > Properties > Alert System >
    Enable mail profile = PerfilTiendaG5). Luego REINICIAR el Agent. */
EXEC msdb.dbo.sp_set_sqlagent_properties
     @email_save_in_sent_folder = 1,
     @databasemail_profile      = N'PerfilTiendaG5',
     @use_databasemail          = 1;
GO

/* ---------- 6. Correo de verificación de la configuración ---------- */
EXEC msdb.dbo.sp_send_dbmail
     @profile_name = N'PerfilTiendaG5',
     @recipients   = N'<<<correo_que_recibe_alertas@gmail.com>>>',
     @subject      = N'[TiendaG5] Database Mail configurado',
     @body         = N'La configuración de Database Mail funciona. Este correo solo verifica la configuración; las notificaciones reales las envían el Job y sp_AlertaStockBajo.';
GO

/* ---------- 7. Revisión de la cola y del log ---------- */
WAITFOR DELAY '00:00:10';
SELECT TOP 10 mailitem_id, recipients, subject, sent_status, send_request_date, sent_date
FROM msdb.dbo.sysmail_allitems ORDER BY mailitem_id DESC;

SELECT TOP 10 log_date, event_type, description
FROM msdb.dbo.sysmail_event_log ORDER BY log_id DESC;
GO
