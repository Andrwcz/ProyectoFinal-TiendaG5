# Instalación de SQL Server 2022 Developer + SSMS (Windows)

## 1. SQL Server 2022 Developer (gratis)
1. Descargar desde la página oficial de Microsoft: **microsoft.com/sql-server/sql-server-downloads** → *Developer* → "Descargar ahora" (`SQL2022-SSEI-Dev.exe`).
2. Ejecutar el instalador → elegir **Personalizada (Custom)**.
3. En *SQL Server Installation Center* → **New SQL Server standalone installation**.
4. Edición: **Developer**. Aceptar licencia.
5. Características: marcar **Database Engine Services** (las demás no son necesarias).
6. Instancia: **Default instance** (`MSSQLSERVER`). Así el servidor se llama igual que la PC.
7. *Server Configuration*: poner **SQL Server Agent** en *Startup Type = Automatic*.
8. *Database Engine Configuration*:
   - **Mixed Mode** (SQL Server y Windows) → escribir una contraseña para `sa`.
   - **Add Current User** (para ser administrador).
9. Instalar y esperar a que todo quede en verde.

## 2. SQL Server Management Studio (SSMS)
1. Buscar "Download SSMS" en learn.microsoft.com y descargar la versión más reciente.
2. Instalar con las opciones por defecto.
3. Abrir SSMS → *Server name*: `localhost` (o `.`), *Authentication*: Windows Authentication → marcar **Trust server certificate** → Connect.

## 3. Verificaciones
```sql
SELECT @@VERSION;                                  -- debe decir Developer Edition
SELECT SERVERPROPERTY('IsIntegratedSecurityOnly'); -- 0 = modo mixto
EXEC xp_servicecontrol 'QUERYSTATE', 'SQLServerAGENT';  -- Running.
```
En SSMS, el nodo **SQL Server Agent** debe tener flecha verde. Si tiene una X roja: clic derecho → *Start*.

## 4. Git (ya está instalado en la PC)
```powershell
cd ProyectoFinal
git log --oneline   # historial de evolución del proyecto
git tag             # v1.0 y v2.0
```
