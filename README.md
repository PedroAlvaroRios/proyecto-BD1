# Proyecto Semestral BD1 — Sistema de Gestión de Almacenes (WMS `mini_mundo_almacen`)

Sistema relacional normalizado (**MySQL 8+**, InnoDB, `utf8mb4_unicode_ci`) para la gestión de almacenes con trazabilidad de ubicaciones físicas, lotes (FEFO), inventario, movimientos, auditorías, documentos contables, pagos y guías de despacho, acompañado de un backend Python con **Patrón DAO** y un explorador web local.

- **Documentación Institucional y Normalización (UNF → 5FN, DER, Diccionario de Datos):** [DOCUMENTACION_PROYECTO_BD1.md](./DOCUMENTACION_PROYECTO_BD1.md)
- **Manual Técnico:** [MANUAL_TECNICO.md](./MANUAL_TECNICO.md)
- **Manual de Usuario:** [MANUAL_USUARIO.md](./MANUAL_USUARIO.md)
- **Guía de Contribuidores:** [CONTRIBUTING.md](./CONTRIBUTING.md)

## Estructura del Proyecto

- `data/`: 22 archivos CSV normalizados y consistentes listos para carga portable mediante `python/init_db.py`.
- `sql/01_schema_ddl.sql`: Creación limpia de `mini_mundo_almacen` con 22 tablas normalizadas (3FN/BCNF/4FN/5FN), PKs, FKs, `CHECK`, `ENUM`, `UNIQUE` e índices `IDX_`.
- `sql/02_seed_dml.sql`: Datos semilla equivalentes a `data/*.csv` para ejecución directa desde MySQL Workbench o CLI.
- `sql/03_programabilidad_y_seguridad.sql`: 5 Vistas, 6 Triggers, 3 Procedimientos Almacenados con transacciones TCL (`START TRANSACTION`, `SAVEPOINT`, `COMMIT`, `ROLLBACK`) y Roles DCL (`CREATE ROLE`, `GRANT`).
- `sql/04_reportes_y_consultas.sql`: Consultas operativas, analíticas (JOINs, `GROUP BY`/`HAVING`, `CASE`/`IF`, fechas, CTEs/subconsultas) consumidas por el explorador web (`-- @tab:`).
- `sql/05_analisis_rendimiento_y_pruebas.sql`: Análisis `EXPLAIN` / `EXPLAIN ANALYZE`, `SHOW STATUS`, `PERFORMANCE_SCHEMA` y casos de prueba de integridad.
- `python/`: Configuración (`.env` / `config.py`), cargador portable (`init_db.py`), capa de acceso a datos (`python/dao/conexion.py`, `python/dao/wms_dao.py`), script de prueba (`connect_mysql.py`) y servidor HTTP (`modelo/servidor_wms.py`).
- `vista/`: Interfaz web local (`index.html`, `styles.css`, `app.js`).

## Puesta en Marcha Rápida (PowerShell)

### 1. Configurar variables de entorno y dependencias Python

```powershell
Copy-Item .env.example .env
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

Edita `.env` con tus credenciales locales de MySQL (`DB_USER`, `DB_PASSWORD`, etc.).

### 2. Inicializar la base de datos en MySQL 8 (sin usar `<` en PowerShell)

Opción recomendada (carga DDL, todos los CSV de `data/` y programabilidad automáticamente):

```powershell
.\.venv\Scripts\python.exe .\python\init_db.py
```

Alternativa directa con MySQL CLI en PowerShell (usando pipe `|` en lugar de `<`):

```powershell
Get-Content .\sql\01_schema_ddl.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p
Get-Content .\sql\02_seed_dml.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
Get-Content .\sql\03_programabilidad_y_seguridad.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
```

*(Opcional)* Para ejecutar el análisis de rendimiento y pruebas transaccionales:

```powershell
Get-Content .\sql\05_analisis_rendimiento_y_pruebas.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
```

### 3. Probar la conexión y ejecutar el explorador WMS

```powershell
.\.venv\Scripts\python.exe .\python\connect_mysql.py
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

Abre la URL mostrada en la terminal (por defecto `http://127.0.0.1:8080`), ingresa tus credenciales de MySQL si no están prefijadas y explora las consultas, el dashboard de 5 gráficos y los 7 reportes.
