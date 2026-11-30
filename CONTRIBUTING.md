# Guía para contribuidores

## Requisitos

- MySQL 8.0.16 o posterior. El esquema utiliza restricciones `CHECK`.
- Una cuenta de MySQL con permisos para crear la base de datos y sus tablas.
- Para importar `productos.csv`, el cliente y el servidor MySQL deben permitir `LOAD DATA LOCAL INFILE`.
- Para la aplicación web local: Python 3.10 o posterior con pip.
- Visual Studio Code es opcional; también se pueden ejecutar los scripts desde el cliente de MySQL.

## Extensiones de Visual Studio Code

Para conectarse a MySQL desde VS Code, se recomienda instalar:

- **SQLTools**.
- **SQLTools MySQL/MariaDB** (driver de SQLTools).

El proyecto también contiene `mini_mundo_almacen/mini_mundo_almacen.sqlproj`, que utiliza el SDK `Microsoft.Build.Sql`. Si se desea trabajar con ese proyecto de SQL Server, instalar las extensiones de VS Code **SQL Server (mssql)** y **SQL Database Projects**. Este flujo es distinto del esquema principal: los scripts de la raíz usan sintaxis de MySQL, por lo que el `.sqlproj` no debe considerarse una forma validada de compilar esos scripts.

La extensión **PowerShell** es opcional y solo mejora la experiencia al usar PowerShell en VS Code.

## Conectar desde Python

La aplicación web y el ejemplo de conexión reutilizan la base MySQL `mini_mundo_almacen` creada por `sql/01_schema_ddl.sql`; no se instala una instancia adicional de la base de datos. Antes de ejecutarlos, asegúrate de que el servicio MySQL esté iniciado y que la base de datos ya exista.

Copia `.env.example` a `.env` o define las variables de conexión en PowerShell (usa credenciales locales, nunca las subas al repositorio):

```powershell
Copy-Item .env.example .env
```

```powershell
$env:DB_HOST = "localhost"
$env:DB_PORT = "3306"
$env:DB_NAME = "mini_mundo_almacen"
$env:DB_USER = "root"
$env:DB_PASSWORD = "tu_clave_local"
```

### Python

Desde la carpeta raíz del repositorio:

```powershell
py -3.14 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe .\python\connect_mysql.py
```

El driver es **MySQL Connector/Python**, declarado en `requirements.txt`. La aplicación utiliza el patrón DAO en `python/dao/` y solo admite consultas de lectura; su frontend está en `vista` y el backend en `python/modelo`. Para iniciarla desde la raíz del repositorio:

```powershell
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

El servidor abre el navegador y muestra la dirección local en la terminal. Mantén abierta la terminal; `Ctrl+C` lo apaga. Si Windows no permite el puerto predeterminado, se selecciona automáticamente un puerto disponible. Para solicitar uno específico, establece `$env:WMS_HTTP_PORT = "8081"` antes de iniciar; si Windows lo bloquea, quita esa variable para volver a la selección automática.

## Preparar y ejecutar la base de datos MySQL

1. Clonar el repositorio y abrir su carpeta raíz en VS Code o en una terminal.
2. Configurar `.env` (copiando `.env.example`) y ejecutar el inicializador portable:

   ```powershell
   .\.venv\Scripts\python.exe .\python\init_db.py
   ```

   O ejecutar manualmente los scripts en PowerShell mediante pipe (`|`, ya que PowerShell no admite `<`):

   ```powershell
   Get-Content .\sql\01_schema_ddl.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p
   Get-Content .\sql\02_seed_dml.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
   Get-Content .\sql\03_programabilidad_y_seguridad.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
   ```

3. *(Opcional)* Ejecutar `sql\04_reportes_y_consultas.sql` (también cargado automáticamente por el servidor web) y `sql\05_analisis_rendimiento_y_pruebas.sql` para pruebas `EXPLAIN`, `PERFORMANCE_SCHEMA`, integridad y TCL.

`productos.csv` y `productos.txt` permanecen como archivos de referencia del catálogo maestro cargado en `sql/02_seed_dml.sql`. `Mini Mundo.txt` describe los requisitos iniciales del dominio y [DOCUMENTACION_PROYECTO_BD1.md](./DOCUMENTACION_PROYECTO_BD1.md) consolida la especificación normalizada completa.

## Conexión desde SQLTools

Crear una conexión local con los datos propios del equipo:

- Driver: MySQL/MariaDB.
- Servidor: `localhost` si MySQL está instalado localmente.
- Puerto: `3306`, salvo que la instalación use otro.
- Usuario y contraseña: los configurados localmente.
- Base de datos: `mini_mundo_almacen` después de ejecutar `almacen.sql`.

No compartir contraseñas ni subir una conexión local al repositorio. Los archivos actuales de `.vscode` contienen ajustes propios del equipo (conexión local y una ruta absoluta); no son necesarios para ejecutar la base de datos y deben mantenerse fuera de los commits salvo que se vuelvan portables y se revisen antes.

## Git y GitHub

Al clonar el repositorio, Git configura el remoto `origin` automáticamente. Revisarlo con:

```powershell
git remote -v
```

Si `origin` existe pero apunta a otra URL, cambiarlo con:

```powershell
git remote set-url origin https://github.com/PedroAlvaroRios/proyecto-BD1.git
```

No usar `git remote add origin` si ya existe un remoto con ese nombre. Antes de subir cambios, actualizar la rama de trabajo y resolver cualquier conflicto. No usar `git push --force` para resolver rechazos sin coordinarlo con los demás contribuidores.
