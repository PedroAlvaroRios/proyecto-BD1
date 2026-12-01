# Proyecto Semestral BD1 — Sistema de Gestión de Almacenes (WMS `mini_mundo_almacen`)

Sistema relacional normalizado (**MySQL 8.0+**, motor `InnoDB`, `utf8mb4_unicode_ci`) para la gestión integral de almacenes con trazabilidad por ubicaciones físicas, lotes (**FEFO**), estados de stock, reglas de reposición, movimientos, auditorías físicas, documentos contables, pagos, guías de despacho y **autenticación/control de acceso por roles (RBAC)**, acompañado de un backend Python con **Patrón DAO** y un explorador web interactivo.

- **Documentación Institucional y Normalización (UNF → 5FN, 12 Principios de Codd, DER, Diccionario de Datos, RBAC):** [DOCUMENTACION_PROYECTO_BD1.md](./DOCUMENTACION_PROYECTO_BD1.md)
- **Manual Técnico:** [MANUAL_TECNICO.md](./MANUAL_TECNICO.md)
- **Manual de Usuario:** [MANUAL_USUARIO.md](./MANUAL_USUARIO.md)
- **Guía de Contribuidores:** [CONTRIBUTING.md](./CONTRIBUTING.md)

---

## Perfiles RBAC y Credenciales Demo

| Perfil | Usuario | Contraseña | Permisos en la Web y Backend |
| :--- | :--- | :--- | :--- |
| **Administrador (`ADMIN`)** | `admin` | `admin123` | Visualización completa + creación/edición en vivo de Productos, Reglas de reorden, Lotes, Proveedores, Clientes, Transportistas y registro de Movimientos/Pagos vía SPs TCL (auditados en `log_historico` / vista `bitacora`). |
| **Usuario (`USUARIO`)** | `usuario` | `usuario123` | **Solo lectura:** acceso al Dashboard estadístico, 7 Reportes y 23 consultas del Explorador WMS. Cualquier intento de escritura es bloqueado con `403 Forbidden`. |

*(Las contraseñas se almacenan en `usuario_sistema` con hash `PBKDF2-HMAC-SHA256` y salt aleatorio; las sesiones usan tokens `secrets.token_urlsafe(32)` y cookies `HttpOnly; SameSite=Lax`).*

---

## Arquitectura y Estructura del Proyecto

- **`data/`**: **23 archivos CSV** normalizados y consistentes (**386 registros** iniciales), incluyendo `usuarios_sistema.csv`, `productos.csv` (100 activos + 2 inactivos), `producto_proveedor.csv` (N:M), `movimientos.csv` (18 movimientos en 12 meses de `2025-12` a `2026-11`), `reglas_reorden.csv`, `lotes.csv`, etc.
- **`sql/`**:
  - `01_schema_ddl.sql`: Recreación limpia de `mini_mundo_almacen` con **23 tablas normalizadas** (3FN/BCNF/4FN/5FN), incluyendo `usuario_sistema`, PKs simples/compuestas, FKs explícitas (`fk_*`), `CHECK`/`UNIQUE`/`ENUM`/`NOT NULL` e índices `IDX_*`.
  - `02_seed_dml.sql`: Script DML equivalente a `data/*.csv` para ejecución directa desde MySQL Workbench o CLI.
  - `03_programabilidad_y_seguridad.sql`: **6 vistas** (`v_inventario_detallado`, `v_movimientos_detallados`, `v_alertas_reorden`, `v_auditoria_diferencias`, `v_estado_cuentas_documentos`, `bitacora`), **6 triggers**, **3 procedimientos almacenados TCL** (`START TRANSACTION`, `SAVEPOINT`, `COMMIT`, `ROLLBACK`, `FOR UPDATE`) y **4 roles DCL** (`rol_wms_admin`, `rol_wms_operador`, `rol_wms_auditor`, `rol_wms_consulta`).
  - `04_reportes_y_consultas.sql`: **23 consultas** (`-- @tab:`) de solo lectura (`SELECT` / `WITH`).
  - `05_analisis_rendimiento_y_pruebas.sql`: Pruebas `EXPLAIN`, `EXPLAIN ANALYZE`, `SHOW STATUS`, `PERFORMANCE_SCHEMA` y casos TCL.
- **`python/`**:
  - `config.py` + `.env.example` y `security.py` (PBKDF2-SHA256).
  - `init_db.py`: Inicializador portable (ejecuta `01_schema_ddl.sql`, carga `data/*.csv` vía `executemany` sin `LOAD DATA LOCAL INFILE`, aplica `03_programabilidad_y_seguridad.sql`).
  - `dao/`: `conexion.py`, `wms_dao.py` (solo lectura), `auth_dao.py` (login RBAC) y `admin_dao.py` (CRUD parametrizado + SPs + auditoría en `log_historico`/`bitacora`).
  - `modelo/servidor_wms.py`: Servidor HTTP local (`127.0.0.1`) con sesiones, RBAC estricto y endpoints REST `/api/login`, `/api/logout`, `/api/me` y `/api/admin/*`.
- **`vista/`**: Interfaz web (`index.html`, `styles.css`, `app.js`) con pantalla de Login, badge de rol, panel de gestión y edición en vivo (`ADMIN`) con refresco automático de tablas, 5 gráficos y reportes.

---

## Puesta en Marcha Rápida (PowerShell)

> **Importante:** PowerShell no admite `<`. Usa `python\init_db.py` o el operador pipe (`|`) con `Get-Content ... -Raw`.

### 1. Configurar entorno e inicializar MySQL 8

```powershell
Copy-Item .env.example .env
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe .\python\init_db.py
```

Salida esperada: `23 tablas, 6 vistas, 6 triggers, 3 procedimientos` y `386 filas` cargadas.

*(Alternativa manual en PowerShell usando `|` en lugar de `<`:)*

```powershell
Get-Content .\sql\01_schema_ddl.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p
Get-Content .\sql\02_seed_dml.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
Get-Content .\sql\03_programabilidad_y_seguridad.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
```

### 2. Verificar conexión e iniciar la aplicación web

```powershell
.\.venv\Scripts\python.exe .\python\connect_mysql.py
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

O en un solo comando para reinicializar y abrir el sistema:

```powershell
.\.venv\Scripts\python.exe .\python\init_db.py; .\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

Abre `http://127.0.0.1:8080` e inicia sesión como `admin` (`admin123`) o `usuario` (`usuario123`).
