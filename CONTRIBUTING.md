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

La aplicación web y el ejemplo de conexión reutilizan la base MySQL `mini_mundo_almacen` creada por `almacen.sql`; no se instala una instancia adicional de la base de datos. Antes de ejecutarlos, asegúrate de que el servicio MySQL esté iniciado y que la base de datos ya exista.

Define las variables de conexión en PowerShell (usa las credenciales locales, no las guardes en el repositorio):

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

El driver es **MySQL Connector/Python**, declarado en `requirements.txt`. La aplicación solo admite consultas `SELECT`; su frontend está en `vista` y el backend en `python/modelo`. Para iniciarla desde la raíz del repositorio:

```powershell
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

El servidor abre el navegador y muestra la dirección local en la terminal. Mantén abierta la terminal; `Ctrl+C` lo apaga. Si Windows no permite el puerto predeterminado, se selecciona automáticamente un puerto disponible. Para solicitar uno específico, establece `$env:WMS_HTTP_PORT = "8081"` antes de iniciar; si Windows lo bloquea, quita esa variable para volver a la selección automática.

## Preparar y ejecutar la base de datos MySQL

1. Clonar el repositorio y abrir su carpeta raíz en VS Code o en una terminal.
2. Abrir `almacen.sql` y cambiar la ruta absoluta de `LOAD DATA LOCAL INFILE` para que apunte al archivo `productos.csv` en la copia local del contribuidor. La ruta que contiene el script corresponde a la computadora donde se preparó y no funcionará automáticamente en otros equipos.
3. Ejecutar `almacen.sql` conectado a MySQL. Por ejemplo, desde PowerShell, en la carpeta raíz:

   ```powershell
   mysql --local-infile=1 -u root -p < almacen.sql
   ```

   Cambiar `root` por el usuario local si corresponde. Si MySQL rechaza `LOCAL INFILE`, comprobar que `local_infile` esté habilitado en el servidor y en el cliente.
4. Después de crear e importar el esquema base, hacer una copia de seguridad y ejecutar `wms_extension.sql` una sola vez. Crea las tablas del WMS y transforma el inventario actual para controlarlo por ubicación; conserva el inventario anterior como `inventario_resumen`. Esta migración no es para volver a ejecutarse.
5. Si se necesitan registros ilustrativos para las consultas de documentos, pagos, despachos, lotes y auditorías, ejecutar opcionalmente `wms_datos_demo.sql`. Sus datos están marcados como demostrativos.
6. Ejecutar `verificacion_csv.sql` para revisar los productos importados y `consultas.sql` para explorar las relaciones y los datos. `consultas.sql` contiene consultas de lectura.

`productos.csv` es el archivo importado por el script. `productos.txt` es una copia legible de los datos, no el archivo que carga `almacen.sql`. `Mini Mundo.txt` describe los requisitos del dominio. `prueba.sql` crea una base de datos separada llamada `crud_python` y es independiente del inventario.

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
