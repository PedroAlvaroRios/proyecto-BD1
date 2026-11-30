# Manual Técnico — Sistema WMS Mini Mundo Almacén

## 1. Arquitectura

El sistema implementa una arquitectura por capas separada por responsabilidades:

- **`sql/`**: Scripts modulares para MySQL 8.0+ (`01_schema_ddl.sql`, `02_seed_dml.sql`, `03_programabilidad_y_seguridad.sql`, `04_reportes_y_consultas.sql`, `05_analisis_rendimiento_y_pruebas.sql`).
- **`python/config.py`**: Lectura de variables de entorno y archivo `.env` (referencia en `.env.example`).
- **`python/dao/`**: Patrón DAO (`DatabaseConnectionManager` en `conexion.py` y `WmsDao` en `wms_dao.py`) con consultas SQL parametrizadas (`%s`) y manejo transaccional (`commit()` / `rollback()`).
- **`python/modelo/servidor_wms.py`**: Servidor HTTP local (`127.0.0.1`) que sirve la vista y expone la API REST interna de solo lectura.
- **`vista/`**: Frontend estático (`index.html`, `styles.css`, `app.js`) con Canvas API.

El navegador nunca accede directamente a MySQL. El backend valida origen local y permite únicamente sentencias `SELECT` o CTEs `WITH ... SELECT` registradas o parametrizadas.

## 2. Requisitos

- Windows 10/11.
- Python 3.10 o posterior.
- MySQL 8.0.16 o posterior (`InnoDB`, soporte completo de `CHECK`, `CREATE ROLE` y `EXPLAIN ANALYZE`).
- `mysql-connector-python>=9.4,<10` (definido en `requirements.txt`).
- Navegador moderno con soporte Canvas.

## 3. Instalación y Configuración

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
Copy-Item .env.example .env
```

Completar `.env` localmente (el archivo `.env` está excluido en `.gitignore`).

## 4. Creación de la Base de Datos (PowerShell sin operador `<`)

Método recomendado (ejecuta `01_schema_ddl.sql`, carga los CSV de `data/` y aplica `03_programabilidad_y_seguridad.sql`):

```powershell
.\.venv\Scripts\python.exe .\python\init_db.py
```

Alternativa manual en PowerShell mediante pipe (`|`):

```powershell
Get-Content .\sql\01_schema_ddl.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p
Get-Content .\sql\02_seed_dml.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
Get-Content .\sql\03_programabilidad_y_seguridad.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
Get-Content .\sql\05_analisis_rendimiento_y_pruebas.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
```

> **Nota:** `01_schema_ddl.sql` recrea `mini_mundo_almacen` limpiamente. `03_programabilidad_y_seguridad.sql` crea las vistas, triggers, procedimientos almacenados TCL y roles DCL (`rol_wms_admin`, `rol_wms_operador`, `rol_wms_auditor`, `rol_wms_consulta`).

## 5. Ejecución

```powershell
.\.venv\Scripts\python.exe .\python\connect_mysql.py
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

Para fijar un puerto específico:

```powershell
$env:WMS_HTTP_PORT = "8081"
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

## 6. API Interna

- `GET /api/config`: devuelve los valores predeterminados de conexión (`DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`).
- `GET /api/status`: indica si existe conexión MySQL activa.
- `GET /api/queries`: devuelve las pestañas `-- @tab:` cargadas desde `sql/04_reportes_y_consultas.sql`.
- `POST /api/connect`: establece la conexión mediante `DatabaseConnectionManager.connect()`.
- `POST /api/queries/run`: ejecuta una consulta de lectura registrada a través de `WmsDao.execute_query_tab()`.
- `POST /api/dashboard`: obtiene las 5 series estadísticas mediante `WmsDao.get_dashboard_charts()`.
- `POST /api/reports`: genera reportes parametrizados (`general`, `dates`, `grouped`, `detailed`, `historical`, `top10`, `alerts`) mediante `WmsDao.get_report()`.

## 7. Seguridad y Diagnóstico

- No se almacenan contraseñas en el repositorio ni en el navegador.
- El usuario de aplicación web sugerido (`'wms_web_lectura'@'localhost'`) posee únicamente el rol `rol_wms_consulta` (`SELECT`).
- **Error `10013`:** cambiar o quitar `WMS_HTTP_PORT`.
- **Error de conexión / base desconocida:** verificar servicio MySQL 8 y orden de ejecución `01` → `02` → `03`.
