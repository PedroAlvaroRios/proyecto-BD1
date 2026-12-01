# Guía para Contribuidores

## Requisitos

- **MySQL 8.0.16 o posterior** (`InnoDB`, soporte completo de `CHECK`, `CREATE ROLE`, `EXPLAIN ANALYZE` y `PERFORMANCE_SCHEMA`).
- Una cuenta de MySQL con permisos para crear la base de datos `mini_mundo_almacen`, sus tablas, vistas, triggers, procedimientos y roles.
- **Python 3.10 o posterior** con `pip` (`mysql-connector-python>=9.4,<10` en `requirements.txt`).
- **Visual Studio Code** (opcional; también se pueden ejecutar los scripts desde MySQL Workbench o CLI).
- *(Nota: Ya no es necesario habilitar `LOAD DATA LOCAL INFILE`; `python/init_db.py` carga todos los CSV de `data/` mediante inserción parametrizada `executemany`).*

---

## Extensiones de Visual Studio Code Recomendadas

- **SQLTools** y **SQLTools MySQL/MariaDB** (driver de SQLTools).
- **PowerShell** (opcional, mejora la experiencia de terminal en VS Code).
- *(Nota: `mini_mundo_almacen/mini_mundo_almacen.sqlproj` corresponde a un proyecto heredado con SDK `Microsoft.Build.Sql` para SQL Server; los scripts oficiales del proyecto están en `sql/` con sintaxis MySQL 8).*

---

## Configurar y Conectar desde Python

1. Copia `.env.example` a `.env` y coloca tus credenciales locales (nunca subas `.env` al repositorio; está en `.gitignore`):

   ```powershell
   Copy-Item .env.example .env
   ```

2. Crea/activa el entorno virtual e instala dependencias desde la raíz del proyecto:

   ```powershell
   py -3.14 -m venv .venv
   .\.venv\Scripts\python.exe -m pip install -r requirements.txt
   ```

3. Inicializa la base de datos (esquema `01`, 23 CSVs de `data/`, programabilidad/RBAC `03`):

   ```powershell
   .\.venv\Scripts\python.exe .\python\init_db.py
   ```

4. Prueba la conexión y levanta el servidor web local:

   ```powershell
   .\.venv\Scripts\python.exe .\python\connect_mysql.py
   .\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
   ```

El backend utiliza el patrón DAO en `python/dao/` (`conexion.py`, `wms_dao.py`, `auth_dao.py`, `admin_dao.py`), hashing `PBKDF2-HMAC-SHA256` en `python/security.py` y control RBAC con dos perfiles (`ADMIN` y `USUARIO`).

---

## Ejecución Manual de Scripts SQL en PowerShell (sin `<`)

PowerShell no admite el operador `<`. Si prefieres ejecutar los scripts manualmente con `mysql.exe`, usa el operador pipe (`|`):

```powershell
Get-Content .\sql\01_schema_ddl.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p
Get-Content .\sql\02_seed_dml.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
Get-Content .\sql\03_programabilidad_y_seguridad.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
Get-Content .\sql\05_analisis_rendimiento_y_pruebas.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
```

`productos.csv` y `productos.txt` en la raíz permanecen como archivos de referencia del catálogo maestro incorporado en `data/productos.csv` y `sql/02_seed_dml.sql`. La especificación completa de diseño y normalización se encuentra en [DOCUMENTACION_PROYECTO_BD1.md](./DOCUMENTACION_PROYECTO_BD1.md).

---

## Conexión desde SQLTools

- **Driver:** MySQL/MariaDB
- **Servidor:** `localhost` | **Puerto:** `3306`
- **Base de datos:** `mini_mundo_almacen` (después de ejecutar `python\init_db.py` o `sql\01_schema_ddl.sql`)
- **Usuario y contraseña:** los configurados localmente (nunca compartir contraseñas ni subir configuraciones locales al repositorio).

---

## Git y GitHub

Revisa tu remoto con `git remote -v` antes de subir cambios y coordina siempre con el equipo antes de reescribir historial.
