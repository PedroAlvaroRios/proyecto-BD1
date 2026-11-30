# Proyecto Semestral BD1 — Sistema de Gestión de Almacenes (WMS `mini_mundo_almacen`)

Sistema relacional normalizado (**MySQL 8.0+**, motor `InnoDB`, `utf8mb4_unicode_ci`) para la gestión integral de almacenes con trazabilidad por ubicaciones físicas, lotes (**FEFO**), estados de stock, reglas de reposición, movimientos, auditorías físicas, documentos contables, pagos y guías de despacho, acompañado de un backend Python con **Patrón DAO** y un explorador web local.

- **Documentación Institucional y Normalización (UNF → 5FN, 12 Principios de Codd, DER, Diccionario de Datos):** [DOCUMENTACION_PROYECTO_BD1.md](./DOCUMENTACION_PROYECTO_BD1.md)
- **Manual Técnico:** [MANUAL_TECNICO.md](./MANUAL_TECNICO.md)
- **Manual de Usuario:** [MANUAL_USUARIO.md](./MANUAL_USUARIO.md)
- **Guía de Contribuidores:** [CONTRIBUTING.md](./CONTRIBUTING.md)

---

## Arquitectura y Estructura del Proyecto

- **`data/`**: **22 archivos CSV** normalizados y consistentes (**384 registros** iniciales) listos para carga portable mediante `python/init_db.py`:
  - Maestros y catálogos: `almacenes.csv`, `sectores.csv`, `empleados.csv`, `categorias.csv`, `proveedores.csv`, `clientes.csv`, `productos.csv` (100 activos + 2 históricos inactivos), `producto_proveedor.csv` (relación N:M), `estados_stock.csv`, `transportistas.csv`.
  - Operación y trazabilidad: `ubicaciones.csv`, `lotes.csv` (vigentes, próximos a vencer y vencidos), `inventario.csv`, `reglas_reorden.csv` (incluye productos bajo stock mínimo para alertas), `movimientos.csv` (18 movimientos distribuidos en los últimos 12 meses de `2025-12` a `2026-11`), `detalle_movimiento.csv`, `auditorias.csv`, `auditoria_detalle.csv`, `documentos_contables.csv`, `pagos.csv`, `guias_despacho.csv`, `log_historico.csv`.
- **`sql/`**:
  - `01_schema_ddl.sql`: Recreación limpia de `mini_mundo_almacen` con **22 tablas normalizadas** (3FN/BCNF/4FN/5FN), PKs simples y compuestas, FKs explícitas (`fk_*`), restricciones `CHECK`/`UNIQUE`/`ENUM`/`NOT NULL` e índices `IDX_*`.
  - `02_seed_dml.sql`: Script DML 100% equivalente a `data/*.csv` para ejecución directa desde MySQL Workbench o CLI.
  - `03_programabilidad_y_seguridad.sql`: **5 vistas** (`v_inventario_detallado`, `v_movimientos_detallados`, `v_alertas_reorden`, `v_auditoria_diferencias`, `v_estado_cuentas_documentos`), **6 triggers** (validación de contraparte XOR proveedor/cliente, calidad de lotes, actualización automática de inventario y bitácora, validación de saldo y estado de pagos), **3 procedimientos almacenados TCL** (`START TRANSACTION`, `SAVEPOINT`, `COMMIT`, `ROLLBACK`, `FOR UPDATE`, `EXIT HANDLER`) y **4 roles DCL** (`rol_wms_admin`, `rol_wms_operador`, `rol_wms_auditor`, `rol_wms_consulta` + usuario sugerido `'wms_web_lectura'@'localhost'`).
  - `04_reportes_y_consultas.sql`: **23 consultas** (`-- @tab:`) de solo lectura con `JOIN`s múltiples, agregaciones (`GROUP BY`, `HAVING`), condicionales (`CASE WHEN`, `IF`), funciones de fecha, funciones de sistema, subconsultas y CTEs (`WITH`).
  - `05_analisis_rendimiento_y_pruebas.sql`: Pruebas de rendimiento (`EXPLAIN`, `EXPLAIN ANALYZE`, `SHOW INDEX`, `SHOW STATUS`, `PERFORMANCE_SCHEMA`), llamadas transaccionales válidas y casos negativos documentados.
- **`python/`**:
  - `config.py` + `.env.example`: Configuración externalizada en `.env` (sin contraseñas en el repositorio).
  - `init_db.py`: Inicializador portable (ejecuta `01_schema_ddl.sql`, inserta `data/*.csv` vía `executemany` sin depender de `LOAD DATA LOCAL INFILE`, aplica `03_programabilidad_y_seguridad.sql` y verifica los objetos creados).
  - `dao/conexion.py` y `dao/wms_dao.py`: Capa DAO con consultas SQL parametrizadas (`%s`) y soporte transaccional.
  - `connect_mysql.py`: Script rápido de verificación de conexión.
  - `modelo/servidor_wms.py`: Servidor HTTP local (`127.0.0.1`), con auto-conexión desde `.env` al arrancar (y respaldo automático si el formulario web se envía sin contraseña).
- **`vista/`**: Interfaz web (`index.html`, `styles.css`, `app.js`) con 5 gráficos en tiempo real, 7 reportes paramétricos (rango inicial `2026-08-31` a `2026-11-30`) y explorador de las 23 consultas SQL.

---

## Puesta en Marcha Rápida (PowerShell)

> **Importante:** PowerShell no admite el operador `<` para redirigir archivos. Usa `python\init_db.py` o el operador pipe (`|`) con `Get-Content ... -Raw`.

### 1. Instalar dependencias y configurar `.env`

```powershell
Copy-Item .env.example .env
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

Edita `.env` y coloca tus credenciales locales de MySQL (`DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`).

### 2. Inicializar la base de datos en MySQL 8

**Opción recomendada (portable con `data/*.csv`):**

```powershell
.\.venv\Scripts\python.exe .\python\init_db.py
```

Salida esperada: `22 tablas, 5 vistas, 6 triggers, 3 procedimientos` y `384 filas` cargadas.

**Alternativa manual en PowerShell usando MySQL CLI (`|` en lugar de `<`):**

```powershell
Get-Content .\sql\01_schema_ddl.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p
Get-Content .\sql\02_seed_dml.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
Get-Content .\sql\03_programabilidad_y_seguridad.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
```

*(Opcional)* Ejecutar pruebas de rendimiento (`EXPLAIN ANALYZE`, `PERFORMANCE_SCHEMA`) y procedimientos TCL:

```powershell
Get-Content .\sql\05_analisis_rendimiento_y_pruebas.sql -Raw | & "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p mini_mundo_almacen
```

### 3. Verificar conexión e iniciar la aplicación web

```powershell
.\.venv\Scripts\python.exe .\python\connect_mysql.py
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

También puedes reinicializar e iniciar la web en un solo paso:

```powershell
.\.venv\Scripts\python.exe .\python\init_db.py; .\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

Al iniciar, el servidor se conecta automáticamente si `.env` tiene `DB_PASSWORD` configurado y abre `http://127.0.0.1:8080` mostrando el **Dashboard estadístico** (5 gráficos), los **Reportes del sistema** (7 tipos) y las **23 pestañas de consultas SQL**.
