# Manual Técnico — Sistema WMS Mini Mundo Almacén

## 1. Arquitectura General

El sistema implementa una arquitectura por capas separada por responsabilidades:

- **`sql/`**: Scripts modulares para MySQL 8.0+ (`InnoDB`, `utf8mb4_unicode_ci`):
  - `01_schema_ddl.sql`: Creación limpia de `mini_mundo_almacen` con **23 tablas normalizadas** (incluyendo `usuario_sistema`).
  - `02_seed_dml.sql`: Datos semilla equivalentes a `data/*.csv` (**386 registros**).
  - `03_programabilidad_y_seguridad.sql`: **6 vistas** (`v_inventario_detallado`, `v_movimientos_detallados`, `v_alertas_reorden`, `v_auditoria_diferencias`, `v_estado_cuentas_documentos`, `bitacora`), **6 triggers**, **3 procedimientos almacenados TCL** (`sp_registrar_movimiento_simple`, `sp_registrar_pago_documento`, `sp_cerrar_auditoria_inventario`) y **4 roles DCL** (`rol_wms_admin`, `rol_wms_operador`, `rol_wms_auditor`, `rol_wms_consulta`).
  - `04_reportes_y_consultas.sql`: **23 consultas** (`-- @tab:`) de solo lectura (`SELECT` / `WITH`).
  - `05_analisis_rendimiento_y_pruebas.sql`: Pruebas `EXPLAIN`, `EXPLAIN ANALYZE`, `SHOW INDEX`, `SHOW STATUS`, `PERFORMANCE_SCHEMA` y casos TCL.
- **`data/`**: **23 archivos CSV** normalizados cargados de forma portable mediante `python/init_db.py` (`executemany`, sin `LOAD DATA LOCAL INFILE`).
- **`python/`**:
  - `config.py`: Carga de `.env` y variables de entorno (plantilla en `.env.example`).
  - `security.py`: Hashing y verificación `PBKDF2-HMAC-SHA256` (`260,000` iteraciones + salt aleatorio de 16 bytes) mediante `hashlib.pbkdf2_hmac` y `hmac.compare_digest`.
  - `init_db.py`: Inicializador automático (ejecuta DDL, inserta los 23 CSVs en orden referencial y aplica programabilidad/DCL).
  - `connect_mysql.py`: Verificación rápida de conexión y conteo de productos.
  - `dao/conexion.py`: `DatabaseConnectionManager` con bloqueo `RLock` y contexto transaccional `commit()`/`rollback()`.
  - `dao/wms_dao.py`: Consultas parametrizadas de lectura (`SELECT`/`WITH`), 5 series del Dashboard y 7 reportes.
  - `dao/auth_dao.py`: Autenticación segura contra `usuario_sistema` (validando `activo = TRUE`).
  - `dao/admin_dao.py`: Operaciones CRUD parametrizadas (`%s`), invocación de procedimientos almacenados (`callproc`) y auditoría automática en `log_historico` / vista `bitacora`.
  - `modelo/servidor_wms.py`: Servidor HTTP local (`127.0.0.1`) con sesiones en memoria (`secrets.token_urlsafe(32)`, TTL 8 horas), cookie `HttpOnly; SameSite=Lax`, soporte `Authorization: Bearer` y validación RBAC estricta (`401`/`403`).
- **`vista/`**: Frontend estático (`index.html`, `styles.css`, `app.js`) con Content Security Policy estricto, login, modal CRUD y refresco reactivo automático tras cada escritura.

---

## 2. Requisitos e Instalación

- Windows 10/11, Python 3.10+ y MySQL 8.0.16+ (`InnoDB`).
- Dependencia Python: `mysql-connector-python>=9.4,<10` (`requirements.txt`).

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
Copy-Item .env.example .env
```

Configura `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` y `DB_PASSWORD` en `.env` (archivo excluido de Git).

---

## 3. Inicialización de la Base de Datos (PowerShell sin `<`)

**Método recomendado (`init_db.py`):**

```powershell
.\.venv\Scripts\python.exe .\python\init_db.py
```

**Alternativa manual en PowerShell mediante pipe (`|`):**

```powershell
Get-Content .\sql\01_schema_ddl.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p
Get-Content .\sql\02_seed_dml.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
Get-Content .\sql\03_programabilidad_y_seguridad.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
Get-Content .\sql\05_analisis_rendimiento_y_pruebas.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
```

---

## 4. API Interna y Control RBAC

### Autenticación y Configuración
- `GET /api/config`: Devuelve valores por defecto de conexión (`host`, `port`, `database`, `username`, `has_env_password`). Nunca expone `DB_PASSWORD`.
- `GET /api/status`: Estado de la conexión MySQL en el servidor.
- `POST /api/login`: Valida `username` y `password` contra `usuario_sistema`; si `.env` define `DB_PASSWORD`, auto-conecta a MySQL si aún no estaba conectado. Devuelve `{authenticated, user, token}` y cookie `HttpOnly`. Responde `401` ante credenciales inválidas.
- `POST /api/logout`: Invalida la sesión en memoria y limpia la cookie.
- `GET /api/me`: Devuelve el usuario autenticado y su rol (`ADMIN` o `USUARIO`), o `401`.

### Lectura Autenticada (`ADMIN` y `USUARIO`)
- `GET /api/queries`: Lista las 23 pestañas `-- @tab:` cargadas de `sql/04_reportes_y_consultas.sql`.
- `POST /api/queries/run`: Ejecuta una pestaña validando estrictamente sentencias `SELECT` o `WITH`.
- `POST /api/dashboard`: Devuelve las 5 series (`warehouses`, `movements`, `states`, `top_products`, `monthly`).
- `POST /api/reports`: Ejecuta reportes parametrizados (`general`, `dates`, `grouped`, `detailed`, `historical`, `top10`, `alerts`).

### Escritura y Gestión Administrativa (Exclusivo `ADMIN` — `403 Forbidden` para `USUARIO`)
- `POST /api/connect`: Permite al `ADMIN` reconectar a otra instancia/base MySQL.
- `GET /api/admin/catalogos`: Catálogos auxiliares (`almacenes`, `categorias`, `productos`, `empleados`, `ubicaciones`, `lotes`, `documentos_pendientes`).
- `GET / POST /api/admin/productos` y `PUT /api/admin/productos/<id>`
- `GET / POST /api/admin/reglas-reorden` y `PUT /api/admin/reglas-reorden/<id_almacen>/<id_producto>`
- `GET / POST /api/admin/lotes` y `PUT /api/admin/lotes/<id>`
- `GET / POST /api/admin/proveedores` y `PUT /api/admin/proveedores/<id>`
- `GET / POST /api/admin/clientes` y `PUT /api/admin/clientes/<id>`
- `GET / POST /api/admin/transportistas` y `PUT /api/admin/transportistas/<id>`
- `POST /api/admin/movimientos`: Invoca `sp_registrar_movimiento_simple`.
- `POST /api/admin/pagos`: Invoca `sp_registrar_pago_documento`.

---

## 5. Ejecución y Diagnóstico

```powershell
.\.venv\Scripts\python.exe .\python\connect_mysql.py
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

- **Error `404: Ruta API no encontrada` al iniciar sesión:** Suele ocurrir si quedó un proceso antiguo de `servidor_wms.py` corriendo en el puerto `8080`. Detén el proceso previo (`Ctrl+C` o `Stop-Process -Id <PID>`) y vuelve a iniciar `servidor_wms.py`.
- **Puerto `8080` ocupado (`10013`):** Define `$env:WMS_HTTP_PORT = "8081"` o deja que el servidor seleccione un puerto libre quitando la variable.
- **Credenciales semilla en `usuario_sistema`:** `admin` / `admin123` (`ADMIN`) y `usuario` / `usuario123` (`USUARIO`).
