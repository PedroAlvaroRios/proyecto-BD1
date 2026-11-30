# Manual Técnico — Sistema WMS Mini Mundo Almacén

## 1. Arquitectura

- **`sql/`**: Scripts modulares para MySQL 8.0+ (`01_schema_ddl.sql` con 23 tablas, `02_seed_dml.sql`, `03_programabilidad_y_seguridad.sql` con 6 vistas —incluyendo `bitacora`—, 6 triggers, 3 SPs TCL y 4 roles DCL, `04_reportes_y_consultas.sql` y `05_analisis_rendimiento_y_pruebas.sql`).
- **`data/`**: 23 archivos CSV normalizados cargados de forma portable por `python/init_db.py`.
- **`python/security.py` & `python/config.py`**: Hashing PBKDF2-HMAC-SHA256 (`260,000` iteraciones + salt aleatorio) y configuración `.env`.
- **`python/dao/`**:
  - `conexion.py`: `DatabaseConnectionManager` con bloqueos `RLock` y contexto transaccional `commit()`/`rollback()`.
  - `wms_dao.py`: Consultas parametrizadas de solo lectura (`SELECT`/`WITH`) para Dashboard, Reportes y Explorador.
  - `auth_dao.py`: Autenticación segura contra `usuario_sistema`.
  - `admin_dao.py`: Operaciones CRUD parametrizadas, invocación de SPs (`callproc`) y auditoría automática en `log_historico`.
- **`python/modelo/servidor_wms.py`**: Servidor HTTP local (`127.0.0.1`) con sesiones en memoria (`secrets.token_urlsafe(32)`), cookies `HttpOnly; SameSite=Lax`, soporte `Bearer` y validación estricta de rol `ADMIN` (`401`/`403`).
- **`vista/`**: Frontend estático (`index.html`, `styles.css`, `app.js`) con CSP estricto, login, modal CRUD y refresco reactivo de vistas.

## 2. API Interna y Control RBAC

- `POST /api/login`, `POST /api/logout`, `GET /api/me`: Gestión de sesión y perfil (`ADMIN` | `USUARIO`).
- `GET /api/config`, `GET /api/status`: Configuración predeterminada y estado MySQL.
- `GET /api/queries`, `POST /api/queries/run`, `POST /api/dashboard`, `POST /api/reports`: Requieren sesión iniciada (`401` si anónimo); accesibles a `ADMIN` y `USUARIO`.
- `GET /api/admin/catalogos`, `GET/POST /api/admin/{productos|reglas-reorden|lotes|proveedores|clientes|transportistas}`, `PUT /api/admin/<entidad>/<id>`, `POST /api/admin/movimientos`, `POST /api/admin/pagos`: Requieren estrictamente rol `ADMIN` (`403 Forbidden` para `USUARIO`).

## 3. Inicialización y Pruebas en PowerShell

```powershell
.\.venv\Scripts\python.exe .\python\init_db.py
.\.venv\Scripts\python.exe .\python\connect_mysql.py
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

Credenciales semilla en `usuario_sistema`:
- `admin` / `admin123` (`ADMIN`)
- `usuario` / `usuario123` (`USUARIO`)
