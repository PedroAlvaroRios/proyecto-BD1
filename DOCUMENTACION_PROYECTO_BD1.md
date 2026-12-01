# UNIVERSIDAD NUR
## BASE DE DATOS - I | Proyecto Semestral
### Sistema de Gestión de Almacenes con Trazabilidad Logística (WMS — `mini_mundo_almacen`)

---

## Contenido

- [UNIVERSIDAD NUR](#universidad-nur)
  - [BASE DE DATOS - I | Proyecto Semestral](#base-de-datos---i--proyecto-semestral)
    - [Sistema de Gestión de Almacenes con Trazabilidad Logística (WMS — `mini_mundo_almacen`)](#sistema-de-gestión-de-almacenes-con-trazabilidad-logística-wms--mini_mundo_almacen)
  - [Contenido](#contenido)
  - [1. Mini Mundo](#1-mini-mundo)
  - [2. Descripción del Problema](#2-descripción-del-problema)
  - [3. Justificación](#3-justificación)
  - [4. Objetivos](#4-objetivos)
    - [Objetivo General](#objetivo-general)
    - [Objetivos Específicos](#objetivos-específicos)
  - [5. Delimitación](#5-delimitación)
    - [Alcance del Proyecto](#alcance-del-proyecto)
    - [Exclusiones](#exclusiones)
  - [6. Relevancia](#6-relevancia)
  - [7. Herramientas Sugeridas](#7-herramientas-sugeridas)
  - [8. Tópicos Clave Cubiertos por el Proyecto](#8-tópicos-clave-cubiertos-por-el-proyecto)
  - [9. Anexo Técnico A: Análisis de los 12 Principios de Codd](#9-anexo-técnico-a-análisis-de-los-12-principios-de-codd)
  - [10. Anexo Técnico B: Proceso Paso a Paso de Normalización (UNF → 5FN)](#10-anexo-técnico-b-proceso-paso-a-paso-de-normalización-unf--5fn)
    - [10.1 Estado Inicial: Forma No Normalizada (UNF)](#101-estado-inicial-forma-no-normalizada-unf)
    - [10.2 Transformación a Primera Forma Normal (1FN)](#102-transformación-a-primera-forma-normal-1fn)
    - [10.3 Transformación a Segunda Forma Normal (2FN)](#103-transformación-a-segunda-forma-normal-2fn)
    - [10.4 Transformación a Tercera Forma Normal (3FN)](#104-transformación-a-tercera-forma-normal-3fn)
    - [10.5 Validación de Forma Normal de Boyce-Codd (BCNF)](#105-validación-de-forma-normal-de-boyce-codd-bcnf)
    - [10.6 Evaluación de Cuarta Forma Normal (4FN) y Quinta Forma Normal (5FN)](#106-evaluación-de-cuarta-forma-normal-4fn-y-quinta-forma-normal-5fn)
  - [11. Anexo Técnico C: Diagrama Entidad-Relación (DER)](#11-anexo-técnico-c-diagrama-entidad-relación-der)
  - [12. Anexo Técnico D: Modelo Relacional Detallado](#12-anexo-técnico-d-modelo-relacional-detallado)
    - [Seguridad Aplicativa y RBAC (Backend + Base de Datos)](#seguridad-aplicativa-y-rbac-backend--base-de-datos)
  - [13. Anexo Técnico E: Diccionario de Datos Completo](#13-anexo-técnico-e-diccionario-de-datos-completo)
  - [14. Anexo Técnico F: Programabilidad, TCL y Seguridad DCL/RBAC](#14-anexo-técnico-f-programabilidad-tcl-y-seguridad-dclrbac)
    - [14.1 Vistas de Negocio (6)](#141-vistas-de-negocio-6)
    - [14.2 Triggers de Integridad (6)](#142-triggers-de-integridad-6)
    - [14.3 Procedimientos Almacenados con TCL (3)](#143-procedimientos-almacenados-con-tcl-3)
    - [14.4 Roles DCL en MySQL y Usuarios RBAC en la Web](#144-roles-dcl-en-mysql-y-usuarios-rbac-en-la-web)

---

## 1. Mini Mundo

Una empresa distribuidora opera múltiples almacenes físicos (`almacen`) para resguardar, controlar y despachar productos de consumo masivo agrupados en categorías (`categoria`: Bebidas, Limpieza, Abarrotes). Cada almacén cuenta con un código único, nombre, dirección y capacidad medida en metros cuadrados, y organiza internamente su personal por sectores operativos (`sector`: Operaciones, Recepción, Despacho, Control de Calidad). Cada empleado (`empleado`) trabaja asignado a un único almacén y a un único sector.

Dentro de cada almacén existen ubicaciones físicas (`ubicacion`) identificadas de forma jerárquica por pasillo, estantería, nivel y bin, además de un código de barras único. Los productos (`producto`) se identifican mediante su SKU, precio unitario de venta y unidad de medida, y pueden ser abastecidos por uno o varios proveedores (`proveedor`) mediante la relación N:M `producto_proveedor` (registrando costo de compra, tiempo de entrega y proveedor principal). Para garantizar trazabilidad sanitaria y rotación **FEFO** (*First Expired, First Out*), la mercadería se controla por lotes (`lote`) con fechas de fabricación, vencimiento y estado de calidad.

El inventario (`inventario`) registra la cantidad existente exacta por cada terna `(ubicacion, lote, estado_stock)`, diferenciando mercadería `DISPONIBLE`, `DANADO`, `RESERVADO` o en `CUARENTENA`. Cada par `(almacen, producto)` posee políticas de reposición en `regla_reorden` (`stock_minimo`, `punto_reorden`, `stock_maximo`).

Las operaciones de ingreso, salida o ajuste se registran como movimientos (`movimiento`) encabezados por un empleado responsable —cuya asignación determina el almacén donde ocurre la operación— y detallados por ubicación y lote en `detalle_movimiento`. El ciclo administrativo se completa con documentos contables (`documento_contable` emitidos a proveedores o clientes `cliente`), pagos (`pago`), guías de despacho (`guia_despacho`) asignadas a transportistas (`transportista`), auditorías físicas (`auditoria_inventario` y `auditoria_inventario_detalle`), bitácora de auditoría (`log_historico`, expuesta también como vista `bitacora`) y usuarios del sistema (`usuario_sistema`) con control de acceso por roles (`ADMIN` y `USUARIO`).

---

## 2. Descripción del Problema

Antes de la refactorización y estandarización del esquema, la operación y los scripts heredados presentaban problemas estructurales críticos:

1. **Redundancia de datos y dependencias transitivas:**
   - La tabla `inventario` almacenaba simultáneamente `id_almacen` e `id_ubicacion` (cuando `id_ubicacion → id_almacen`), así como `id_producto` e `id_lote` (cuando `id_lote → id_producto`).
   - La tabla `movimiento` duplicaba `id_almacen` junto a `id_empleado` (`id_empleado → id_almacen`).
   - El atributo `stock_minimo` estaba duplicado en `producto` y en `regla_reorden`.
   - Existía una tabla residual `inventario_resumen` duplicando totales de existencias.
   - `guia_despacho` repetía el nombre del transportista como texto libre sin catálogo normalizado.
2. **Anomalías de actualización, inserción y eliminación:**
   - `auditoria_inventario_detalle` persistía la columna derivada `diferencia`, generando riesgo de inconsistencia ante actualizaciones parciales.
   - En MySQL, la clave única `(id_ubicacion, id_producto, id_lote, id_estado)` con `id_lote NULL` permitía insertar registros duplicados porque `NULL != NULL`.
   - `detalle_movimiento` no registraba `id_ubicacion` ni `id_lote`, impidiendo actualizar automáticamente el inventario físico por lote y ubicación.
3. **Riesgos de integridad de dominio y ausencia de control transaccional:**
   - Múltiples columnas de estado y tipo carecían de restricciones `ENUM` o `CHECK`.
   - `documento_contable` no validaba la exclusividad entre proveedor y cliente.
   - No existían procedimientos almacenados con manejo transaccional (`TCL`), triggers de validación ni control de acceso basado en roles (`DCL`).

---

## 3. Justificación

Implementar una base de datos relacional normalizada bajo **MySQL 8 (InnoDB)** hasta **BCNF, 4FN y 5FN** elimina las redundancias estructurales y garantiza tres pilares fundamentales para un WMS:

1. **Integridad garantizada en el motor:** Mediante claves primarias compuestas y subrogadas, claves foráneas con políticas explícitas `ON UPDATE CASCADE / ON DELETE RESTRICT`, restricciones `CHECK`, `UNIQUE`, `NOT NULL` y `ENUM`, ninguna aplicación cliente puede introducir datos huérfanos, saldos negativos ni documentos sin contraparte.
2. **Trazabilidad completa y atomicidad transaccional:** Al vincular cada movimiento a `(ubicacion, lote)` y automatizar la actualización de `inventario` y `log_historico` dentro de transacciones `START TRANSACTION / COMMIT / ROLLBACK` con `SAVEPOINT`, el sistema asegura consistencia ACID ante fallos concurrentes.
3. **Confiabilidad analítica y desempeño predecible:** La normalización junto con índices explícitos (`IDX_<tabla>_<columna>`) y vistas consolidadas permite generar alertas de reorden, picking FEFO y reportes financieros sin ambigüedades ni discrepancias entre tablas.

---

## 4. Objetivos

### Objetivo General
Diseñar, normalizar e implementar una base de datos relacional robusta en MySQL 8 para el Sistema de Gestión de Almacenes (`mini_mundo_almacen`), integrada con una capa de acceso a datos en Python bajo el patrón DAO y respaldada por documentación técnica estandarizada.

### Objetivos Específicos
- Aplicar rigurosamente la teoría de normalización desde **UNF** hasta **1FN, 2FN, 3FN, BCNF, 4FN y 5FN**, validando los **12 Principios de Codd**.
- Implementar integridad referencial, de entidad y de dominio mediante restricciones DDL explícitas (`PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `CHECK`, `ENUM`, `NOT NULL`).
- Desarrollar programabilidad en base de datos mediante **Vistas** (`6` vistas incluyendo `bitacora`), **Triggers** (`6` triggers), **Procedimientos Almacenados** con control transaccional **TCL** (`START TRANSACTION`, `SAVEPOINT`, `COMMIT`, `ROLLBACK`) y esquema de privilegios **DCL** (`CREATE ROLE`, `GRANT`).
- Optimizar consultas SQL críticas mediante indexación explícita y diagnóstico con `EXPLAIN`, `EXPLAIN ANALYZE`, `SHOW STATUS` y `PERFORMANCE_SCHEMA`, generando reportes gerenciales y operativos clave del negocio.
- Refactorizar el backend Python aplicando el **Patrón DAO** (`wms_dao.py`, `auth_dao.py`, `admin_dao.py`), carga portable de `23` archivos CSV (`init_db.py`), autenticación **PBKDF2-SHA256** (`security.py`) con control **RBAC** (`ADMIN` / `USUARIO`) y externalización de credenciales (`.env.example`).

---

## 5. Delimitación

### Alcance del Proyecto
- Modelado lógico, normalización y script DDL modular completo para MySQL 8.0+ (`InnoDB`, `utf8mb4_unicode_ci`) con **23 tablas base normalizadas** (incluyendo `usuario_sistema` para autenticación y control de acceso por roles RBAC).
- Carga de datos semilla consistentes (`100` productos activos del catálogo base + `2` históricos inactivos, almacenes, sectores, empleados, proveedores N:M, ubicaciones, lotes, inventario, reglas de reorden, movimientos, documentos, pagos, guías, auditorías y usuarios RBAC con hash PBKDF2-SHA256).
- Capa de programabilidad (6 vistas —incluyendo `bitacora` sobre `log_historico`—, 6 triggers, 3 procedimientos almacenados transaccionales) y seguridad RBAC con 4 roles DCL.
- Aplicación web local en Python (`http.server` + `mysql-connector-python` con patrón DAO) y frontend HTML/CSS/JS en `vista/` con inicio de sesión RBAC: rol `USUARIO` (solo lectura en Dashboard, 7 reportes y 23 consultas) y rol `ADMIN` (edición y creación en vivo mediante endpoints parametrizados y procedimientos almacenados con registro automático en `bitacora`).

### Exclusiones
- No incluye facturación electrónica tributaria conectada a servicios gubernamentales externos.
- El explorador SQL libre en la interfaz web (`vista/`) permanece restringido exclusivamente a sentencias de lectura (`SELECT` / `WITH`); toda escritura desde la web requiere sesión `ADMIN` y se canaliza mediante endpoints DAO validados y procedimientos almacenados TCL.
- El archivo heredado `mini_mundo_almacen/mini_mundo_almacen.sqlproj` (formato SQL Server) queda fuera del alcance del motor MySQL 8 implementado.

---

## 6. Relevancia

- **Impacto operativo:** Reduce quiebres de stock y pérdidas por vencimiento mediante alertas automáticas de punto de reorden (`v_alertas_reorden`) y despacho priorizado por FEFO (`fecha_vencimiento ASC`). Además, controla exactamente en qué pasillo, estantería, nivel y bin se ubica cada lote.
- **Impacto en la toma de decisiones:** Provee indicadores en tiempo real sobre valorización de inventario por almacén, rotación de productos (Top 10 y clasificación ABC), saldos pendientes de facturas (`v_estado_cuentas_documentos`), discrepancias de conteo físico (`v_auditoria_diferencias`) y trazabilidad histórica de cambios.

---

## 7. Herramientas Sugeridas

| Categoría | Herramienta / Tecnología | Uso en el Proyecto |
| :--- | :--- | :--- |
| **Motor de Base de Datos** | **MySQL 8.0+** (Motor `InnoDB`, `utf8mb4_unicode_ci`) | Almacenamiento relacional, integridad referencial/CHECK, vistas, triggers, SPs TCL y roles DCL. |
| **Lenguaje Backend** | **Python 3.10+** (`mysql-connector-python>=9.4,<10`) | Carga portable CSV (`init_db.py`), hashing PBKDF2 (`security.py`), capa DAO (`python/dao/`), sesiones RBAC y servidor HTTP local (`servidor_wms.py`). |
| **Frontend Web** | **HTML5, CSS3, JavaScript (Canvas API)** | Interfaz de control (`vista/`) con Login RBAC, edición en vivo (`ADMIN`), explorador SQL (23 pestañas), 7 reportes y 5 gráficos en tiempo real. |
| **IDE de Desarrollo** | **Visual Studio Code** | Edición de scripts SQL, código Python y documentación Markdown. |
| **SGBD / Administración** | **MySQL Workbench / MySQL CLI (`mysql.exe`)** | Ejecución ordenada de scripts DDL/DML/TCL/DCL y administración de usuarios/roles. |
| **Análisis y Optimización** | `EXPLAIN`, `EXPLAIN ANALYZE`, `SHOW STATUS`, `PERFORMANCE_SCHEMA` | Evaluación de planes de ejecución, uso de índices `IDX_` y medición de latencia SQL. |

---

## 8. Tópicos Clave Cubiertos por el Proyecto

1. **Normalización y Teoría Relacional:** Aplicación de los 12 Principios de Codd y descomposición formal UNF → 1FN → 2FN → 3FN → BCNF → 4FN → 5FN.
2. **Integridad y Seguridad (DDL & DCL):** Claves primarias simples y compuestas, claves foráneas con acciones referenciales, `CHECK`, `UNIQUE`, `NOT NULL`, `ENUM`, creación de roles (`CREATE ROLE`) y asignación de privilegios (`GRANT`).
3. **Control Transaccional (TCL):** Procedimientos almacenados con `START TRANSACTION`, `SAVEPOINT`, `COMMIT`, `ROLLBACK`, `RESIGNAL`, `DECLARE EXIT HANDLER FOR SQLEXCEPTION` y bloqueo pesimista `FOR UPDATE`.
4. **Relaciones Compuestas y N:M:** `producto_proveedor`, `regla_reorden`, `detalle_movimiento`, `auditoria_inventario_detalle` e `inventario` (relación ternaria).
5. **Consultas SQL Complejas:** `JOIN` múltiples de 3 a 7 tablas, funciones agregadas (`SUM`, `COUNT`, `AVG`, `MAX`, `MIN`, `GROUP BY`, `HAVING`), condicionales (`CASE WHEN`, `IF`), fechas (`DATEDIFF`, `DATE_FORMAT`, `CURDATE()`, `DATE_ADD`, `DATE_SUB`, `YEAR`, `MONTH`), funciones de sistema (`DATABASE()`, `VERSION()`, `CURRENT_USER()`, `CURRENT_TIMESTAMP()`), subconsultas correlacionadas y CTEs (`WITH`).
6. **Modelado y Optimización:** DER en Mermaid, Modelo Relacional, Diccionario de Datos y análisis con `EXPLAIN` / `PERFORMANCE_SCHEMA`.

---

## 9. Anexo Técnico A: Análisis de los 12 Principios de Codd

A continuación se evalúa el cumplimiento de los 12 principios fundamentales del modelo relacional y diseño normalizado aplicados a `mini_mundo_almacen`:

| # | Principio | Aplicación Concreta en el Proyecto WMS |
| :-: | :--- | :--- |
| **1** | **Unicidad de registros** | Toda tabla posee `PRIMARY KEY` (`AUTO_INCREMENT` o clave compuesta) y claves naturales únicas (`uq_producto_sku`, `uq_almacen_codigo`, `uq_ubicacion_codigo_barras`, `uq_inventario_ubicacion_lote_estado`). |
| **2** | **Integridad de entidad** | Ninguna clave primaria ni componente de clave primaria compuesta admite `NULL` (`NOT NULL` obligatorio, corrigiendo el antiguo `id_lote NULL` en `inventario`). |
| **3** | **Integridad referencial** | Todas las relaciones usan `FOREIGN KEY` explícitas (`fk_<tabla>_<ref>`) con `ON UPDATE CASCADE` y `ON DELETE RESTRICT` (o `CASCADE` en líneas dependientes de cabecera y `SET NULL` en `log_historico` y `usuario_sistema`). |
| **4** | **Integridad de dominio** | Uso estricto de tipos (`DECIMAL(12,2)`, `INT UNSIGNED`, `DATE`, `DATETIME`, `BOOLEAN`), `ENUM` para estados cerrados y cláusulas `CHECK` (`capacidad_m2 > 0`, `precio_unitario > 0`, `cantidad > 0`, `fecha_vencimiento >= fecha_fabricacion`). |
| **5** | **Dependencias funcionales completas** | En relaciones con clave compuesta (`producto_proveedor`, `regla_reorden`, `detalle_movimiento`, `auditoria_inventario_detalle`), todo atributo no clave depende de la clave completa y no de una parte. |
| **6** | **Eliminación de dependencias parciales** | Ningún atributo descriptivo de `producto`, `proveedor`, `almacen` o `movimiento` reside en tablas de detalle N:M; cada entidad mantiene sus atributos propios. |
| **7** | **Eliminación de dependencias transitivas** | Se removieron `id_almacen` e `id_producto` de `inventario`, `id_almacen` de `movimiento`, `diferencia` de `auditoria_inventario_detalle`, y se separó `transportista` de `guia_despacho`. |
| **8** | **Determinación por claves candidatas (BCNF)** | Todo determinante funcional no trivial en cada tabla es superclave (ej. en `ubicacion`, tanto `{id_ubicacion}`, `{codigo_barras}` como `{id_almacen, pasillo, estanteria, nivel, bin}` son claves candidatas). |
| **9** | **Separación de conceptos** | Cada tabla modela un único hecho: almacenes, sectores, empleados, productos, relación producto-proveedor, lotes, ubicaciones, inventario, movimientos, documentos, pagos, transportistas, guías, auditorías, logs y usuarios RBAC (`usuario_sistema`). |
| **10** | **Independencia lógica y física** | Las vistas (`v_inventario_detallado`, `v_movimientos_detallados`, `v_alertas_reorden`, `v_auditoria_diferencias`, `v_estado_cuentas_documentos`, `bitacora`) aíslan a la aplicación Python de cambios internos de almacenamiento; la capa DAO separa SQL de la interfaz HTTP/HTML. |
| **11** | **Atomicidad de valores** | Cada columna almacena un único dato escalar indivisible: nombre y apellido separados en `empleado`; pasillo, estantería, nivel y bin separados en `ubicacion`; líneas detalladas en filas individuales en `detalle_movimiento`. |
| **12** | **Escalabilidad y extensibilidad** | Diseño preparado para nuevos almacenes, múltiples proveedores por producto (`producto_proveedor`), nuevos estados de stock (`estado_stock`) y partición modular de scripts SQL. |

---

## 10. Anexo Técnico B: Proceso Paso a Paso de Normalización (UNF → 5FN)

### 10.1 Estado Inicial: Forma No Normalizada (UNF)

En un escenario inicial sin normalizar (planilla operativa única de almacén), todos los datos de operación logística y contable se concentraban en una relación universal:

$$R_{UNF} = (\text{id\_mov}, \text{fecha}, \text{tipo}, \text{almacen\_nombre}, \text{almacen\_dir}, \text{empleado\_nombre}, \text{sector}, \{ (\text{sku}, \text{producto}, \text{categoria}, \text{proveedores[]}, \text{lote}, \text{vencimiento}, \text{ubicacion}, \text{cantidad}, \text{valor\_unit}) \}, \text{doc\_num}, \text{contraparte}, \text{pagos[]}, \text{transportista\_info})$$

**Problemas detectados en UNF (y parcialmente presentes en el esquema previo):**
- **Grupos repetitivos:** múltiples líneas de productos/lotes por movimiento y múltiples pagos o proveedores por producto.
- **Atributos compuestos:** `ubicacion` y `empleado_nombre` o `transportista_info` concatenados en un solo campo.
- **Anomalía de inserción:** no podía registrarse un producto nuevo o un proveedor sin asociarlo a un movimiento.
- **Anomalía de actualización:** cambiar el teléfono de un proveedor o la dirección de un almacén obligaba a modificar cientos de filas históricas.
- **Anomalía de eliminación:** borrar un movimiento eliminaba la única referencia existente de un lote, cliente o transportista.

---

### 10.2 Transformación a Primera Forma Normal (1FN)

**Regla:** Eliminar grupos repetitivos, garantizar valores atómicos en cada celda y definir claves primarias únicas.

**Acciones aplicadas:**
1. Se descomponen los atributos compuestos en campos atómicos: `empleado(nombre, apellido)` y `ubicacion(pasillo, estanteria, nivel, bin, codigo_barras)`.
2. Se extraen los grupos repetitivos de líneas de movimiento y pagos hacia relaciones independientes (`detalle_movimiento`, `pago`, `producto_proveedor`), asignando PK a cada tabla.

---

### 10.3 Transformación a Segunda Forma Normal (2FN)

**Regla:** Estando en 1FN, todo atributo no primo debe depender funcionalmente de la **totalidad** de la clave primaria (eliminación de dependencias parciales en claves compuestas).

**Análisis sobre claves compuestas:**
- En un esquema mixto donde `detalle_movimiento` tuviera PK `(id_movimiento, id_ubicacion, id_lote)` y además guardara `producto_nombre` o `tipo_movimiento`:
  - `id_movimiento → tipo_movimiento, fecha_movimiento` (dependencia parcial).
  - `id_lote → id_producto → producto_nombre` (dependencia parcial).
- **Descomposición aplicada:**
  - `movimiento(id_movimiento PK, tipo_movimiento, fecha_movimiento, observacion, id_empleado)` conserva solo atributos dependientes de `id_movimiento`.
  - `detalle_movimiento(id_movimiento, id_ubicacion, id_lote PK, cantidad, valor_unitario, impuesto_pct)` conserva únicamente los atributos que dependen de la clave compuesta completa.
  - Igualmente en `producto_proveedor(id_producto, id_proveedor PK, costo_compra, tiempo_entrega_dias, es_principal)` y `regla_reorden(id_almacen, id_producto PK, stock_minimo, punto_reorden, stock_maximo)`.

---

### 10.4 Transformación a Tercera Forma Normal (3FN)

**Regla:** Estando en 2FN, eliminar dependencias transitivas entre atributos no clave ($PK \to A \to B$, donde $A$ no es clave candidata).

**Correcciones reales ejecutadas sobre el proyecto original:**
1. **`inventario`:** Tenía `id_inventario → id_ubicacion → id_almacen` e `id_inventario → id_lote → id_producto`.
   - *Solución:* Se eliminan `id_almacen` e `id_producto` de `inventario`, quedando `(id_inventario, id_ubicacion, id_lote, id_estado, cantidad_existente, fecha_actualizacion)`.
2. **`movimiento`:** Tenía `id_movimiento → id_empleado → id_almacen` (regla del Mini Mundo: cada empleado trabaja en un único almacén).
   - *Solución:* Se elimina `id_almacen` de `movimiento`; el almacén se obtiene sin redundancia vía `empleado.id_almacen` (expuesto en `v_movimientos_detallados`).
3. **`auditoria_inventario_detalle`:** Persistía la columna derivada `diferencia` (`{cantidad_sistema, cantidad_fisica} → diferencia`) y el atributo transitivo `id_producto` (`id_lote → id_producto`).
   - *Solución:* Se eliminan `diferencia` e `id_producto` de la tabla base; `diferencia` se calcula dinámicamente en `v_auditoria_diferencias`.
4. **`guia_despacho`:** Contenía datos descriptivos de empresa transportista repetidos por guía.
   - *Solución:* Se extrae la entidad `transportista(id_transportista, nombre, nit, telefono, activo)` y `guia_despacho` referencia `id_transportista`.
5. **`producto` vs `regla_reorden`:** Se elimina `producto.stock_minimo` que duplicaba la política definida por almacén en `regla_reorden`.

---

### 10.5 Validación de Forma Normal de Boyce-Codd (BCNF)

**Regla:** Para toda dependencia funcional no trivial $X \to Y$ en una relación $R$, $X$ debe ser una **superclave** (contener una clave candidata).

**Verificación explícita por tabla crítica:**
- **`ubicacion`:** Claves candidatas: $CK_1 = \{\text{id\_ubicacion}\}$, $CK_2 = \{\text{codigo\_barras}\}$, $CK_3 = \{\text{id\_almacen, pasillo, estanteria, nivel, bin}\}$. Todas las DFs no triviales tienen como determinante a $CK_1$, $CK_2$ o $CK_3$. Cumple **BCNF**.
- **`empleado`:** Claves candidatas: $\{\text{id\_empleado}\}$, $\{\text{codigo\_empleado}\}$, $\{\text{correo}\}$ (no nulo). No existe ninguna DF entre atributos no clave (`cargo` no determina `sector`, ni `sector` determina `almacen`). Cumple **BCNF**.
- **`producto_proveedor`:** Clave candidata única $\{\text{id\_producto, id\_proveedor}\}$. Ninguno de los atributos (`costo_compra`, `tiempo_entrega_dias`, `es_principal`) determina a un miembro de la clave. Cumple **BCNF**.
- **`documento_contable`:** Claves candidatas: $\{\text{id\_documento}\}$, $\{\text{tipo\_documento, numero\_documento}\}$. Ningún atributo no clave determina a otro. Cumple **BCNF**.

---

### 10.6 Evaluación de Cuarta Forma Normal (4FN) y Quinta Forma Normal (5FN)

- **Cuarta Forma Normal (4FN — Dependencias Multivaluadas $X \twoheadrightarrow Y$):**
  - En una tabla hipotética `producto_info(id_producto, id_proveedor, id_almacen_regla)`, existirían dos hechos independientes: $id\_producto \twoheadrightarrow id\_proveedor$ e $id\_producto \twoheadrightarrow id\_almacen$, produciendo producto cartesiano redundante.
  - Al mantener separados `producto_proveedor(id_producto, id_proveedor, ...)` y `regla_reorden(id_almacen, id_producto, ...)`, ninguna tabla posee dos o más hechos multivaluados independientes. Todas las tablas cumplen **4FN**.

- **Quinta Forma Normal (5FN — Dependencias de Unión / Relaciones Ternarias):**
  - La relación ternaria `inventario(id_ubicacion, id_lote, id_estado, cantidad_existente)` relaciona tres entidades independientes para almacenar la cantidad exacta de un lote en una ubicación física y bajo un estado lógico (`DISPONIBLE`, `DANADO`, `RESERVADO`, `CUARENTENA`).
  - ¿Puede descomponerse en proyecciones binarias `(id_ubicacion, id_lote)`, `(id_lote, id_estado)` y `(id_ubicacion, id_estado)` sin pérdida? **No:** al hacer `JOIN` de las proyecciones binarias se generarían tuplas espurias (por ejemplo, asumir que un lote en `CUARENTENA` en el pasillo A también está en `CUARENTENA` en el pasillo B, o perder la asignación exacta de `cantidad_existente`).
  - Lo mismo aplica para `detalle_movimiento(id_movimiento, id_ubicacion, id_lote, cantidad, valor_unitario, impuesto_pct)`.
  - Por tanto, ambas relaciones ternarias son irreducibles y cumplen **5FN**.

---

## 11. Anexo Técnico C: Diagrama Entidad-Relación (DER)

```mermaid
erDiagram
    ALMACEN ||--o{ EMPLEADO : "emplea"
    SECTOR ||--o{ EMPLEADO : "agrupa"
    ALMACEN ||--o{ UBICACION : "contiene"
    ALMACEN ||--o{ REGLA_REORDEN : "define"
    ALMACEN ||--o{ AUDITORIA_INVENTARIO : "audita"

    CATEGORIA ||--o{ PRODUCTO : "clasifica"
    PRODUCTO ||--o{ PRODUCTO_PROVEEDOR : "abastecido_por"
    PROVEEDOR ||--o{ PRODUCTO_PROVEEDOR : "provee"
    PRODUCTO ||--o{ LOTE : "origina"
    PRODUCTO ||--o{ REGLA_REORDEN : "regula"

    UBICACION ||--o{ INVENTARIO : "aloja"
    LOTE ||--o{ INVENTARIO : "existencia"
    ESTADO_STOCK ||--o{ INVENTARIO : "estado"

    EMPLEADO ||--o{ MOVIMIENTO : "registra"
    MOVIMIENTO ||--o{ DETALLE_MOVIMIENTO : "detalla"
    UBICACION ||--o{ DETALLE_MOVIMIENTO : "ubica"
    LOTE ||--o{ DETALLE_MOVIMIENTO : "mueve"

    EMPLEADO ||--o{ AUDITORIA_INVENTARIO : "ejecuta"
    AUDITORIA_INVENTARIO ||--o{ AUDITORIA_INVENTARIO_DETALLE : "contiene"
    UBICACION ||--o{ AUDITORIA_INVENTARIO_DETALLE : "verifica"
    LOTE ||--o{ AUDITORIA_INVENTARIO_DETALLE : "cuenta"

    PROVEEDOR ||--o{ DOCUMENTO_CONTABLE : "emite"
    CLIENTE ||--o{ DOCUMENTO_CONTABLE : "recibe"
    MOVIMIENTO ||--o{ DOCUMENTO_CONTABLE : "respalda"
    EMPLEADO ||--o{ DOCUMENTO_CONTABLE : "registra"

    DOCUMENTO_CONTABLE ||--o{ PAGO : "cancela"
    EMPLEADO ||--o{ PAGO : "cobra_o_paga"

    DOCUMENTO_CONTABLE ||--o| GUIA_DESPACHO : "despacha"
    TRANSPORTISTA ||--o{ GUIA_DESPACHO : "transporta"
    EMPLEADO ||--o{ GUIA_DESPACHO : "prepara"

    EMPLEADO ||--o{ LOG_HISTORICO : "genera"
    EMPLEADO |o--o{ USUARIO_SISTEMA : "asocia"

    ALMACEN {
        int id_almacen PK
        varchar codigo UK
        varchar nombre UK
        varchar direccion
        decimal capacidad_m2
        boolean activo
    }

    SECTOR {
        int id_sector PK
        varchar nombre UK
        varchar descripcion
        boolean activo
    }

    EMPLEADO {
        int id_empleado PK
        varchar codigo_empleado UK
        varchar nombre
        varchar apellido
        varchar cargo
        varchar telefono
        varchar correo UK
        int id_almacen FK
        int id_sector FK
        boolean activo
        date fecha_ingreso
    }

    CATEGORIA {
        int id_categoria PK
        varchar nombre UK
        varchar descripcion
        boolean activo
    }

    PROVEEDOR {
        int id_proveedor PK
        varchar nombre
        varchar nit UK
        varchar telefono
        varchar correo
        varchar direccion
        boolean activo
    }

    CLIENTE {
        int id_cliente PK
        varchar nombre
        varchar nit UK
        varchar telefono
        varchar correo
        varchar direccion
        boolean activo
    }

    PRODUCTO {
        int id_producto PK
        varchar sku UK
        varchar nombre
        varchar descripcion
        decimal precio_unitario
        enum unidad_medida
        int id_categoria FK
        boolean activo
    }

    PRODUCTO_PROVEEDOR {
        int id_producto PK,FK
        int id_proveedor PK,FK
        decimal costo_compra
        smallint tiempo_entrega_dias
        boolean es_principal
    }

    UBICACION {
        bigint id_ubicacion PK
        int id_almacen FK
        varchar pasillo
        varchar estanteria
        varchar nivel
        varchar bin
        varchar codigo_barras UK
        boolean activa
    }

    LOTE {
        bigint id_lote PK
        int id_producto FK
        varchar numero_lote
        date fecha_fabricacion
        date fecha_vencimiento
        enum estado_calidad
        boolean activo
    }

    ESTADO_STOCK {
        int id_estado PK
        varchar nombre UK
        boolean permite_venta
        varchar descripcion
    }

    INVENTARIO {
        bigint id_inventario PK
        bigint id_ubicacion FK
        bigint id_lote FK
        int id_estado FK
        int cantidad_existente
        datetime fecha_actualizacion
    }

    REGLA_REORDEN {
        int id_almacen PK,FK
        int id_producto PK,FK
        int stock_minimo
        int punto_reorden
        int stock_maximo
    }

    MOVIMIENTO {
        bigint id_movimiento PK
        enum tipo_movimiento
        datetime fecha_movimiento
        varchar observacion
        int id_empleado FK
    }

    DETALLE_MOVIMIENTO {
        bigint id_movimiento PK,FK
        bigint id_ubicacion PK,FK
        bigint id_lote PK,FK
        int cantidad
        decimal valor_unitario
        decimal impuesto_pct
    }

    AUDITORIA_INVENTARIO {
        bigint id_auditoria PK
        datetime fecha_auditoria
        enum tipo
        enum estado
        varchar observacion
        int id_almacen FK
        int id_empleado_auditor FK
    }

    AUDITORIA_INVENTARIO_DETALLE {
        bigint id_auditoria PK,FK
        bigint id_ubicacion PK,FK
        bigint id_lote PK,FK
        int cantidad_sistema
        int cantidad_fisica
    }

    DOCUMENTO_CONTABLE {
        bigint id_documento PK
        enum tipo_documento
        varchar numero_documento
        date fecha_emision
        date fecha_vencimiento
        decimal monto_total
        enum estado
        int id_proveedor FK
        int id_cliente FK
        bigint id_movimiento FK
        int id_empleado_registro FK
    }

    PAGO {
        bigint id_pago PK
        bigint id_documento FK
        date fecha_pago
        decimal monto
        enum metodo_pago
        varchar referencia UK
        int id_empleado_registro FK
    }

    TRANSPORTISTA {
        int id_transportista PK
        varchar nombre
        varchar nit UK
        varchar telefono
        boolean activo
    }

    GUIA_DESPACHO {
        bigint id_guia PK
        bigint id_documento UK,FK
        int id_transportista FK
        varchar numero_guia_seguimiento UK
        enum estado_envio
        int bultos
        decimal peso_kg
        datetime fecha_despacho
        int id_empleado_preparador FK
    }

    LOG_HISTORICO {
        bigint id_log PK
        datetime fecha_hora
        int id_empleado FK
        enum accion
        varchar tabla_afectada
        varchar id_registro_afectado
        text detalle_cambio
    }

    USUARIO_SISTEMA {
        int id_usuario PK
        varchar username UK
        varchar password_hash
        varchar nombre_completo
        enum rol
        int id_empleado FK
        boolean activo
        timestamp creado_en
    }
```

---

## 12. Anexo Técnico D: Modelo Relacional Detallado

Esquema relacional oficial en `sql/01_schema_ddl.sql` (`InnoDB`, `utf8mb4_unicode_ci`):

1. **`almacen`** (`id_almacen` PK, `codigo` UQ, `nombre` UQ, `direccion`, `capacidad_m2` CHECK > 0, `activo`, `fecha_creacion`) — Índice: `IDX_almacen_activo`.
2. **`sector`** (`id_sector` PK, `nombre` UQ, `descripcion`, `activo`).
3. **`empleado`** (`id_empleado` PK, `codigo_empleado` UQ, `nombre`, `apellido`, `cargo`, `telefono`, `correo` UQ, `id_almacen` FK→`almacen`, `id_sector` FK→`sector`, `activo`, `fecha_ingreso`) — Índices: `IDX_empleado_almacen`, `IDX_empleado_sector`, `IDX_empleado_apellido`.
4. **`categoria`** (`id_categoria` PK, `nombre` UQ, `descripcion`, `activo`).
5. **`proveedor`** (`id_proveedor` PK, `nombre`, `nit` UQ, `telefono`, `correo`, `direccion`, `activo`) — Índice: `IDX_proveedor_nombre`.
6. **`cliente`** (`id_cliente` PK, `nombre`, `nit` UQ, `telefono`, `correo`, `direccion`, `activo`) — Índice: `IDX_cliente_nombre`.
7. **`producto`** (`id_producto` PK, `sku` UQ, `nombre`, `descripcion`, `precio_unitario` CHECK > 0, `unidad_medida` ENUM, `id_categoria` FK→`categoria`, `activo`) — Índices: `IDX_producto_categoria`, `IDX_producto_nombre`.
8. **`producto_proveedor`** (`id_producto` PK/FK→`producto`, `id_proveedor` PK/FK→`proveedor`, `costo_compra` CHECK > 0, `tiempo_entrega_dias` CHECK >= 1, `es_principal`) — Índice: `IDX_producto_proveedor_proveedor`.
9. **`ubicacion`** (`id_ubicacion` PK, `id_almacen` FK→`almacen`, `pasillo`, `estanteria`, `nivel`, `bin`, `codigo_barras` UQ, `activa`) — Única compuesta: `uq_ubicacion_posicion(id_almacen, pasillo, estanteria, nivel, bin)` — Índice: `IDX_ubicacion_almacen`.
10. **`lote`** (`id_lote` PK, `id_producto` FK→`producto`, `numero_lote`, `fecha_fabricacion`, `fecha_vencimiento` CHECK >= fabricación, `estado_calidad` ENUM, `activo`) — Única compuesta: `uq_lote_producto_numero(id_producto, numero_lote)` — Índices: `IDX_lote_producto`, `IDX_lote_vencimiento`.
11. **`estado_stock`** (`id_estado` PK, `nombre` UQ, `permite_venta`, `descripcion`).
12. **`inventario`** (`id_inventario` PK, `id_ubicacion` FK→`ubicacion`, `id_lote` FK→`lote`, `id_estado` FK→`estado_stock`, `cantidad_existente`, `fecha_actualizacion`) — Única compuesta: `uq_inventario_ubicacion_lote_estado(id_ubicacion, id_lote, id_estado)` — Índices: `IDX_inventario_ubicacion`, `IDX_inventario_lote`, `IDX_inventario_estado`.
13. **`regla_reorden`** (`id_almacen` PK/FK→`almacen`, `id_producto` PK/FK→`producto`, `stock_minimo`, `punto_reorden`, `stock_maximo` CHECK `stock_maximo >= punto_reorden AND punto_reorden >= stock_minimo`) — Índice: `IDX_regla_reorden_producto`.
14. **`movimiento`** (`id_movimiento` PK, `tipo_movimiento` ENUM, `fecha_movimiento`, `observacion`, `id_empleado` FK→`empleado`) — Índices: `IDX_movimiento_fecha`, `IDX_movimiento_tipo_fecha`, `IDX_movimiento_empleado`.
15. **`detalle_movimiento`** (`id_movimiento` PK/FK→`movimiento`, `id_ubicacion` PK/FK→`ubicacion`, `id_lote` PK/FK→`lote`, `cantidad` CHECK > 0, `valor_unitario` CHECK >= 0, `impuesto_pct` CHECK 0..100) — Índices: `IDX_detalle_movimiento_ubicacion`, `IDX_detalle_movimiento_lote`.
16. **`auditoria_inventario`** (`id_auditoria` PK, `fecha_auditoria`, `tipo` ENUM, `estado` ENUM, `observacion`, `id_almacen` FK→`almacen`, `id_empleado_auditor` FK→`empleado`) — Índices: `IDX_auditoria_fecha`, `IDX_auditoria_almacen`, `IDX_auditoria_empleado`.
17. **`auditoria_inventario_detalle`** (`id_auditoria` PK/FK→`auditoria_inventario`, `id_ubicacion` PK/FK→`ubicacion`, `id_lote` PK/FK→`lote`, `cantidad_sistema`, `cantidad_fisica`) — Índices: `IDX_auditoria_detalle_ubicacion`, `IDX_auditoria_detalle_lote`.
18. **`documento_contable`** (`id_documento` PK, `tipo_documento` ENUM, `numero_documento`, `fecha_emision`, `fecha_vencimiento` CHECK >= emisión, `monto_total` CHECK > 0, `estado` ENUM, `id_proveedor` FK→`proveedor`, `id_cliente` FK→`cliente`, `id_movimiento` FK→`movimiento`, `id_empleado_registro` FK→`empleado`) — Única compuesta: `uq_documento_numero(tipo_documento, numero_documento)` — Contraparte excluyente validada por triggers `trg_documento_bi_contraparte`/`bu` — Índices: `IDX_documento_fecha`, `IDX_documento_proveedor`, `IDX_documento_cliente`, `IDX_documento_movimiento`, `IDX_documento_empleado`.
19. **`pago`** (`id_pago` PK, `id_documento` FK→`documento_contable`, `fecha_pago`, `monto` CHECK > 0, `metodo_pago` ENUM, `referencia` UQ, `id_empleado_registro` FK→`empleado`) — Índices: `IDX_pago_documento`, `IDX_pago_fecha`, `IDX_pago_empleado`.
20. **`transportista`** (`id_transportista` PK, `nombre`, `nit` UQ, `telefono`, `activo`) — Índice: `IDX_transportista_nombre`.
21. **`guia_despacho`** (`id_guia` PK, `id_documento` UQ/FK→`documento_contable`, `id_transportista` FK→`transportista`, `numero_guia_seguimiento` UQ, `estado_envio` ENUM, `bultos` CHECK > 0, `peso_kg` CHECK >= 0, `fecha_despacho`, `id_empleado_preparador` FK→`empleado`) — Índices: `IDX_guia_transportista`, `IDX_guia_empleado`, `IDX_guia_estado`.
22. **`log_historico`** (`id_log` PK, `fecha_hora`, `id_empleado` FK→`empleado`, `accion` ENUM, `tabla_afectada`, `id_registro_afectado`, `detalle_cambio`) — Índices: `IDX_log_fecha`, `IDX_log_empleado`, `IDX_log_registro`. *(Expuesta además mediante la vista `bitacora`).*
23. **`usuario_sistema`** (`id_usuario` PK, `username` UQ, `password_hash` PBKDF2-SHA256, `nombre_completo`, `rol` ENUM `'ADMIN'|'USUARIO'`, `id_empleado` FK→`empleado`, `activo`, `creado_en`) — Índices: `IDX_usuario_sistema_rol`, `IDX_usuario_sistema_empleado`.

*(Nota: son 23 tablas base normalizadas en total, complementadas por 6 vistas incluyendo `bitacora`)*.

### Seguridad Aplicativa y RBAC (Backend + Base de Datos)
- **Autenticación segura:** Las contraseñas de `usuario_sistema` se almacenan mediante `hashlib.pbkdf2_hmac('sha256', ..., 260000)` con salt aleatorio por usuario. Las sesiones web generan tokens con `secrets.token_urlsafe(32)` en memoria y cookie `HttpOnly; SameSite=Lax` (además de soporte `Authorization: Bearer`).
- **Control de acceso por roles:**
  - `ADMIN`: Acceso completo de lectura y escritura vía endpoints `/api/admin/*` (Productos, Reglas de reorden, Lotes, Proveedores, Clientes, Transportistas y SPs transaccionales `sp_registrar_movimiento_simple` / `sp_registrar_pago_documento`). Cada acción queda registrada en `log_historico` / vista `bitacora`.
  - `USUARIO`: Acceso estrictamente de solo lectura al Dashboard, Reportes y Explorador SQL; cualquier petición a `/api/admin/*` es rechazada en el servidor con HTTP `403 Forbidden`.
- **Alineación DCL en MySQL:** Correspondencia directa con los roles de base de datos `rol_wms_admin` y `rol_wms_consulta`.

---

## 13. Anexo Técnico E: Diccionario de Datos Completo

| Tabla | Atributo | Tipo de Dato MySQL | Nulo | Clave | Restricción / Default | Descripción |
| :--- | :--- | :--- | :---: | :---: | :--- | :--- |
| `almacen` | `id_almacen` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador único del almacén |
| `almacen` | `codigo` | `VARCHAR(20)` | NO | UQ | `uq_almacen_codigo` | Código operativo único del almacén |
| `almacen` | `nombre` | `VARCHAR(100)` | NO | UQ | `uq_almacen_nombre` | Nombre comercial del almacén |
| `almacen` | `direccion` | `VARCHAR(200)` | NO | — | — | Dirección física del recinto |
| `almacen` | `capacidad_m2` | `DECIMAL(10,2)` | NO | — | `CHECK (capacidad_m2 > 0)` | Área útil en metros cuadrados |
| `almacen` | `activo` | `BOOLEAN` | NO | IDX | `DEFAULT TRUE` | Indica si el almacén opera |
| `almacen` | `fecha_creacion` | `DATETIME` | NO | — | `DEFAULT CURRENT_TIMESTAMP` | Fecha de alta en el sistema |
| `sector` | `id_sector` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador del sector |
| `sector` | `nombre` | `VARCHAR(80)` | NO | UQ | `uq_sector_nombre` | Nombre del área operativa |
| `sector` | `descripcion` | `VARCHAR(255)` | SÍ | — | — | Detalle de funciones del sector |
| `sector` | `activo` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Estado lógico del sector |
| `empleado` | `id_empleado` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador único del empleado |
| `empleado` | `codigo_empleado` | `VARCHAR(20)` | NO | UQ | `uq_empleado_codigo` | Código interno de nómina |
| `empleado` | `nombre` | `VARCHAR(80)` | NO | — | — | Nombres del empleado |
| `empleado` | `apellido` | `VARCHAR(80)` | NO | IDX | `IDX_empleado_apellido` | Apellidos del empleado |
| `empleado` | `cargo` | `VARCHAR(60)` | NO | — | — | Puesto desempeñado |
| `empleado` | `telefono` | `VARCHAR(25)` | NO | — | — | Teléfono de contacto |
| `empleado` | `correo` | `VARCHAR(120)` | SÍ | UQ | `uq_empleado_correo` | Correo electrónico corporativo |
| `empleado` | `id_almacen` | `INT UNSIGNED` | NO | FK, IDX | `REF almacen(id_almacen)` | Almacén único asignado |
| `empleado` | `id_sector` | `INT UNSIGNED` | NO | FK, IDX | `REF sector(id_sector)` | Sector operativo asignado |
| `empleado` | `activo` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Estado laboral activo/inactivo |
| `empleado` | `fecha_ingreso` | `DATE` | NO | — | — | Fecha de contratación |
| `categoria` | `id_categoria` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador de categoría |
| `categoria` | `nombre` | `VARCHAR(60)` | NO | UQ | `uq_categoria_nombre` | Nombre único de categoría |
| `categoria` | `descripcion` | `VARCHAR(255)` | SÍ | — | — | Descripción de la línea |
| `categoria` | `activo` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Estado lógico de la categoría |
| `proveedor` | `id_proveedor` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador de proveedor |
| `proveedor` | `nombre` | `VARCHAR(100)` | NO | IDX | `IDX_proveedor_nombre` | Razón social del proveedor |
| `proveedor` | `nit` | `VARCHAR(20)` | NO | UQ | `uq_proveedor_nit` | Número de identificación tributaria |
| `proveedor` | `telefono` | `VARCHAR(25)` | NO | — | — | Teléfono comercial |
| `proveedor` | `correo` | `VARCHAR(120)` | SÍ | — | — | Correo de pedidos |
| `proveedor` | `direccion` | `VARCHAR(200)` | NO | — | — | Dirección fiscal/operativa |
| `proveedor` | `activo` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Estado habilitado para compras |
| `cliente` | `id_cliente` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador único de cliente |
| `cliente` | `nombre` | `VARCHAR(100)` | NO | IDX | `IDX_cliente_nombre` | Nombre o razón social |
| `cliente` | `nit` | `VARCHAR(20)` | NO | UQ | `uq_cliente_nit` | NIT o documento fiscal |
| `cliente` | `telefono` | `VARCHAR(25)` | SÍ | — | — | Teléfono de contacto |
| `cliente` | `correo` | `VARCHAR(120)` | SÍ | — | — | Correo de facturación |
| `cliente` | `direccion` | `VARCHAR(200)` | SÍ | — | — | Dirección de entrega |
| `cliente` | `activo` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Estado activo/inactivo |
| `producto` | `id_producto` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador del producto |
| `producto` | `sku` | `VARCHAR(30)` | NO | UQ | `uq_producto_sku` | Código estándar SKU |
| `producto` | `nombre` | `VARCHAR(120)` | NO | IDX | `IDX_producto_nombre` | Nombre descriptivo |
| `producto` | `descripcion` | `VARCHAR(255)` | SÍ | — | — | Especificación técnica o empaque |
| `producto` | `precio_unitario` | `DECIMAL(12,2)` | NO | — | `CHECK (precio_unitario > 0)` | Precio unitario de venta |
| `producto` | `unidad_medida` | `ENUM` | NO | — | `'UNIDAD','CAJA','PAQUETE','LITRO','KILOGRAMO'` | Unidad estándar de manejo |
| `producto` | `id_categoria` | `INT UNSIGNED` | NO | FK, IDX | `REF categoria(id_categoria)` | Categoría asignada |
| `producto` | `activo` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Estado vigente en catálogo |
| `producto_proveedor` | `id_producto` | `INT UNSIGNED` | NO | PK, FK | `REF producto(id_producto)` | Producto abastecido |
| `producto_proveedor` | `id_proveedor` | `INT UNSIGNED` | NO | PK, FK, IDX | `REF proveedor(id_proveedor)` | Proveedor que lo suministra |
| `producto_proveedor` | `costo_compra` | `DECIMAL(12,2)` | NO | — | `CHECK (costo_compra > 0)` | Costo pactado con el proveedor |
| `producto_proveedor` | `tiempo_entrega_dias` | `SMALLINT UNSIGNED` | NO | — | `DEFAULT 3, CHECK (>= 1)` | Lead time en días |
| `producto_proveedor` | `es_principal` | `BOOLEAN` | NO | — | `DEFAULT FALSE` | Marca al proveedor preferente |
| `ubicacion` | `id_ubicacion` | `BIGINT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador de posición física |
| `ubicacion` | `id_almacen` | `INT UNSIGNED` | NO | FK, UQ, IDX | `REF almacen(id_almacen)` | Almacén al que pertenece |
| `ubicacion` | `pasillo` | `VARCHAR(20)` | NO | UQ | `uq_ubicacion_posicion` | Código de pasillo |
| `ubicacion` | `estanteria` | `VARCHAR(20)` | NO | UQ | `uq_ubicacion_posicion` | Código de estantería/rack |
| `ubicacion` | `nivel` | `VARCHAR(20)` | NO | UQ | `uq_ubicacion_posicion` | Nivel vertical |
| `ubicacion` | `bin` | `VARCHAR(20)` | NO | UQ | `uq_ubicacion_posicion` | Casilla específica |
| `ubicacion` | `codigo_barras` | `VARCHAR(100)` | NO | UQ | `uq_ubicacion_codigo_barras` | Código escaneable único |
| `ubicacion` | `activa` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Disponibilidad física del bin |
| `lote` | `id_lote` | `BIGINT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador único de lote |
| `lote` | `id_producto` | `INT UNSIGNED` | NO | FK, UQ, IDX | `REF producto(id_producto)` | Producto perteneciente al lote |
| `lote` | `numero_lote` | `VARCHAR(80)` | NO | UQ | `uq_lote_producto_numero` | Código de lote del fabricante |
| `lote` | `fecha_fabricacion` | `DATE` | SÍ | — | — | Fecha de producción |
| `lote` | `fecha_vencimiento` | `DATE` | SÍ | IDX | `CHECK (>= fecha_fabricacion)` | Fecha límite de consumo (FEFO) |
| `lote` | `estado_calidad` | `ENUM` | NO | — | `'PENDIENTE','APROBADO','RECHAZADO','VENCIDO'` | Dictamen de control de calidad |
| `lote` | `activo` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Estado lógico del lote |
| `estado_stock` | `id_estado` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador de estado lógico |
| `estado_stock` | `nombre` | `VARCHAR(40)` | NO | UQ | `uq_estado_stock_nombre` | Nombre (`DISPONIBLE`, `DANADO`, etc.) |
| `estado_stock` | `permite_venta` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Indica si cuenta como vendible |
| `estado_stock` | `descripcion` | `VARCHAR(150)` | SÍ | — | — | Regla operativa del estado |
| `inventario` | `id_inventario` | `BIGINT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador de registro de stock |
| `inventario` | `id_ubicacion` | `BIGINT UNSIGNED` | NO | FK, UQ, IDX | `REF ubicacion(id_ubicacion)` | Bin físico (determina almacén) |
| `inventario` | `id_lote` | `BIGINT UNSIGNED` | NO | FK, UQ, IDX | `REF lote(id_lote)` | Lote almacenado (determina producto) |
| `inventario` | `id_estado` | `INT UNSIGNED` | NO | FK, UQ, IDX | `DEFAULT 1, REF estado_stock` | Estado lógico del stock |
| `inventario` | `cantidad_existente` | `INT UNSIGNED` | NO | — | `DEFAULT 0` | Unidades físicas actuales |
| `inventario` | `fecha_actualizacion` | `DATETIME` | NO | — | `ON UPDATE CURRENT_TIMESTAMP` | Última modificación del saldo |
| `regla_reorden` | `id_almacen` | `INT UNSIGNED` | NO | PK, FK | `REF almacen(id_almacen)` | Almacén regulado |
| `regla_reorden` | `id_producto` | `INT UNSIGNED` | NO | PK, FK, IDX | `REF producto(id_producto)` | Producto regulado |
| `regla_reorden` | `stock_minimo` | `INT UNSIGNED` | NO | — | `DEFAULT 0` | Stock de seguridad mínimo |
| `regla_reorden` | `punto_reorden` | `INT UNSIGNED` | NO | — | `CHECK (>= stock_minimo)` | Umbral de alerta de compra |
| `regla_reorden` | `stock_maximo` | `INT UNSIGNED` | NO | — | `CHECK (>= punto_reorden)` | Techo máximo de inventario |
| `movimiento` | `id_movimiento` | `BIGINT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Folio del movimiento |
| `movimiento` | `tipo_movimiento` | `ENUM` | NO | IDX | `'ENTRADA','SALIDA','AJUSTE'` | Naturaleza del movimiento |
| `movimiento` | `fecha_movimiento` | `DATETIME` | NO | IDX | `DEFAULT CURRENT_TIMESTAMP` | Fecha y hora de ejecución |
| `movimiento` | `observacion` | `VARCHAR(255)` | SÍ | — | — | Comentario o referencia |
| `movimiento` | `id_empleado` | `INT UNSIGNED` | NO | FK, IDX | `REF empleado(id_empleado)` | Responsable (determina almacén) |
| `detalle_movimiento` | `id_movimiento` | `BIGINT UNSIGNED` | NO | PK, FK | `REF movimiento, ON DELETE CASCADE` | Cabecera del movimiento |
| `detalle_movimiento` | `id_ubicacion` | `BIGINT UNSIGNED` | NO | PK, FK, IDX | `REF ubicacion(id_ubicacion)` | Ubicación afectada |
| `detalle_movimiento` | `id_lote` | `BIGINT UNSIGNED` | NO | PK, FK, IDX | `REF lote(id_lote)` | Lote afectado |
| `detalle_movimiento` | `cantidad` | `INT UNSIGNED` | NO | — | `CHECK (cantidad > 0)` | Cantidad movida |
| `detalle_movimiento` | `valor_unitario` | `DECIMAL(12,2)` | NO | — | `CHECK (valor_unitario >= 0)` | Costo o precio unitario aplicado |
| `detalle_movimiento` | `impuesto_pct` | `DECIMAL(5,2)` | NO | — | `DEFAULT 0.00, CHECK (0..100)` | Porcentaje de impuesto |
| `auditoria_inventario` | `id_auditoria` | `BIGINT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador de auditoría |
| `auditoria_inventario` | `fecha_auditoria` | `DATETIME` | NO | IDX | `DEFAULT CURRENT_TIMESTAMP` | Fecha del conteo |
| `auditoria_inventario` | `tipo` | `ENUM` | NO | — | `'CICLICA','GENERAL','ALEATORIA'` | Modalidad de inventario físico |
| `auditoria_inventario` | `estado` | `ENUM` | NO | — | `DEFAULT 'ABIERTA'` | Flujo de auditoría |
| `auditoria_inventario` | `observacion` | `VARCHAR(255)` | SÍ | — | — | Notas del auditor |
| `auditoria_inventario` | `id_almacen` | `INT UNSIGNED` | NO | FK, IDX | `REF almacen(id_almacen)` | Almacén auditado |
| `auditoria_inventario` | `id_empleado_auditor` | `INT UNSIGNED` | NO | FK, IDX | `REF empleado(id_empleado)` | Auditor responsable |
| `auditoria_inventario_detalle` | `id_auditoria` | `BIGINT UNSIGNED` | NO | PK, FK | `REF auditoria_inventario` | Cabecera de auditoría |
| `auditoria_inventario_detalle` | `id_ubicacion` | `BIGINT UNSIGNED` | NO | PK, FK, IDX | `REF ubicacion(id_ubicacion)` | Bin contado |
| `auditoria_inventario_detalle` | `id_lote` | `BIGINT UNSIGNED` | NO | PK, FK, IDX | `REF lote(id_lote)` | Lote contado |
| `auditoria_inventario_detalle` | `cantidad_sistema` | `INT UNSIGNED` | NO | — | — | Saldo teórico al momento |
| `auditoria_inventario_detalle` | `cantidad_fisica` | `INT UNSIGNED` | NO | — | — | Conteo físico real |
| `documento_contable` | `id_documento` | `BIGINT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador del documento |
| `documento_contable` | `tipo_documento` | `ENUM` | NO | UQ | `'FACTURA_COMPRA','FACTURA_VENTA','NOTA_CREDITO','NOTA_DEBITO'` | Tipo fiscal/contable |
| `documento_contable` | `numero_documento` | `VARCHAR(50)` | NO | UQ | `uq_documento_numero` | Número correlativo |
| `documento_contable` | `fecha_emision` | `DATE` | NO | IDX | `IDX_documento_fecha` | Fecha de emisión |
| `documento_contable` | `fecha_vencimiento` | `DATE` | SÍ | — | `CHECK (>= fecha_emision)` | Fecha límite de pago |
| `documento_contable` | `monto_total` | `DECIMAL(12,2)` | NO | — | `CHECK (monto_total > 0)` | Importe total del documento |
| `documento_contable` | `estado` | `ENUM` | NO | — | `DEFAULT 'EMITIDO'` | `'EMITIDO','PAGADO_PARCIAL','PAGADO','ANULADO'` |
| `documento_contable` | `id_proveedor` | `INT UNSIGNED` | SÍ | FK, IDX | `CHECK excluyente con id_cliente` | Proveedor emisor |
| `documento_contable` | `id_cliente` | `INT UNSIGNED` | SÍ | FK, IDX | `CHECK excluyente con id_proveedor` | Cliente receptor |
| `documento_contable` | `id_movimiento` | `BIGINT UNSIGNED` | SÍ | FK, IDX | `REF movimiento(id_movimiento)` | Movimiento logístico asociado |
| `documento_contable` | `id_empleado_registro` | `INT UNSIGNED` | NO | FK, IDX | `REF empleado(id_empleado)` | Empleado que registra |
| `pago` | `id_pago` | `BIGINT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador del pago |
| `pago` | `id_documento` | `BIGINT UNSIGNED` | NO | FK, IDX | `REF documento_contable` | Documento cancelado |
| `pago` | `fecha_pago` | `DATE` | NO | IDX | `IDX_pago_fecha` | Fecha efectiva del pago |
| `pago` | `monto` | `DECIMAL(12,2)` | NO | — | `CHECK (monto > 0)` | Monto abonado |
| `pago` | `metodo_pago` | `ENUM` | NO | — | `'EFECTIVO','TRANSFERENCIA','TARJETA','CHEQUE'` | Medio de pago |
| `pago` | `referencia` | `VARCHAR(100)` | SÍ | UQ | `uq_pago_referencia` | Comprobante o referencia bancaria |
| `pago` | `id_empleado_registro` | `INT UNSIGNED` | NO | FK, IDX | `REF empleado(id_empleado)` | Empleado registrador |
| `transportista` | `id_transportista` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador del transportista |
| `transportista` | `nombre` | `VARCHAR(100)` | NO | IDX | `IDX_transportista_nombre` | Nombre de la empresa transportista |
| `transportista` | `nit` | `VARCHAR(20)` | NO | UQ | `uq_transportista_nit` | NIT del transportista |
| `transportista` | `telefono` | `VARCHAR(25)` | NO | — | — | Teléfono de coordinación |
| `transportista` | `activo` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Estado operativo |
| `guia_despacho` | `id_guia` | `BIGINT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador de guía |
| `guia_despacho` | `id_documento` | `BIGINT UNSIGNED` | NO | UQ, FK | `REF documento_contable` | Relación 1:1 con documento |
| `guia_despacho` | `id_transportista` | `INT UNSIGNED` | NO | FK, IDX | `REF transportista` | Empresa transportadora |
| `guia_despacho` | `numero_guia_seguimiento` | `VARCHAR(100)` | SÍ | UQ | `uq_guia_seguimiento` | Código de rastreo |
| `guia_despacho` | `estado_envio` | `ENUM` | NO | IDX | `DEFAULT 'PREPARANDO'` | `'PREPARANDO','EN_TRANSITO','ENTREGADO','DEVUELTO','CANCELADO'` |
| `guia_despacho` | `bultos` | `INT UNSIGNED` | NO | — | `DEFAULT 1, CHECK (> 0)` | Cantidad de paquetes |
| `guia_despacho` | `peso_kg` | `DECIMAL(10,3)` | NO | — | `DEFAULT 0.000, CHECK (>= 0)` | Peso bruto total en kg |
| `guia_despacho` | `fecha_despacho` | `DATETIME` | SÍ | — | — | Fecha de salida del almacén |
| `guia_despacho` | `id_empleado_preparador` | `INT UNSIGNED` | NO | FK, IDX | `REF empleado(id_empleado)` | Responsable del despacho |
| `log_historico` | `id_log` | `BIGINT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador secuencial del log |
| `log_historico` | `fecha_hora` | `DATETIME` | NO | IDX | `DEFAULT CURRENT_TIMESTAMP` | Marca de tiempo del evento |
| `log_historico` | `id_empleado` | `INT UNSIGNED` | SÍ | FK, IDX | `REF empleado, ON DELETE SET NULL` | Usuario responsable (o NULL si trigger) |
| `log_historico` | `accion` | `ENUM` | NO | — | `'INSERT','UPDATE','DELETE','MOVIMIENTO','AJUSTE','AUDITORIA'` | Tipo de evento registrado |
| `log_historico` | `tabla_afectada` | `VARCHAR(64)` | NO | IDX | `IDX_log_registro` | Tabla origen del cambio |
| `log_historico` | `id_registro_afectado` | `VARCHAR(100)` | NO | IDX | `IDX_log_registro` | Clave afectada |
| `log_historico` | `detalle_cambio` | `TEXT` | SÍ | — | — | Descripción detallada del cambio |
| `usuario_sistema` | `id_usuario` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Identificador único del usuario |
| `usuario_sistema` | `username` | `VARCHAR(50)` | NO | UQ | `uq_usuario_sistema_username` | Nombre de inicio de sesión |
| `usuario_sistema` | `password_hash` | `VARCHAR(255)` | NO | — | — | Hash PBKDF2-HMAC-SHA256 con salt |
| `usuario_sistema` | `nombre_completo` | `VARCHAR(120)` | NO | — | — | Nombre visible del usuario |
| `usuario_sistema` | `rol` | `ENUM` | NO | IDX | `'ADMIN','USUARIO'` | Perfil RBAC asignado |
| `usuario_sistema` | `id_empleado` | `INT UNSIGNED` | SÍ | FK, IDX | `REF empleado, ON DELETE SET NULL` | Empleado vinculado en nómina |
| `usuario_sistema` | `activo` | `BOOLEAN` | NO | — | `DEFAULT TRUE` | Habilita o bloquea acceso |
| `usuario_sistema` | `creado_en` | `TIMESTAMP` | NO | — | `DEFAULT CURRENT_TIMESTAMP` | Fecha y hora de creación |

---

## 14. Anexo Técnico F: Programabilidad, TCL y Seguridad DCL/RBAC

Implementación definida en [sql/03_programabilidad_y_seguridad.sql](./sql/03_programabilidad_y_seguridad.sql):

### 14.1 Vistas de Negocio (6)
- `v_inventario_detallado`: Consolida existencias por almacén, ubicación, producto, categoría, lote y estado de stock.
- `v_movimientos_detallados`: Reconstruye el almacén vía `empleado.id_almacen`, detalle por ubicación/lote y totales con impuesto.
- `v_alertas_reorden`: Compara stock vendible (`permite_venta = TRUE`) frente a `punto_reorden` en `regla_reorden`.
- `v_auditoria_diferencias`: Calcula dinámicamente `diferencia = cantidad_fisica - cantidad_sistema` sin redundancia 3FN.
- `v_estado_cuentas_documentos`: Consolida `monto_total`, `total_pagado` y `saldo_pendiente` por documento contable.
- `bitacora`: Vista alias sobre `log_historico` con el nombre completo del empleado responsable.

### 14.2 Triggers de Integridad (6)
- `trg_documento_bi_contraparte` / `trg_documento_bu_contraparte`: Garantizan exclusividad `id_proveedor XOR id_cliente`.
- `trg_lote_bu_validar_calidad`: Impide aprobar (`APROBADO`) lotes cuya `fecha_vencimiento` ya caducó.
- `trg_detalle_movimiento_ai`: Valida pertenencia almacén-ubicación, actualiza `inventario` (`AS nuevo ON DUPLICATE KEY UPDATE`) y registra en `log_historico`.
- `trg_pago_bi_validar`: Impide pagar documentos `ANULADO` o exceder `monto_total`.
- `trg_pago_ai_actualizar_estado`: Actualiza automáticamente `documento_contable.estado` (`PAGADO_PARCIAL` / `PAGADO`) y registra en `log_historico`.

### 14.3 Procedimientos Almacenados con TCL (3)
- `sp_registrar_movimiento_simple`: `START TRANSACTION`, `SAVEPOINT sp_despues_cabecera`, `EXIT HANDLER` con `ROLLBACK; RESIGNAL;` y `COMMIT`.
- `sp_registrar_pago_documento`: Bloqueo pesimista `FOR UPDATE` sobre `documento_contable` y confirmación atómica.
- `sp_cerrar_auditoria_inventario`: Verifica líneas contadas, crea `SAVEPOINT sp_antes_cierre`, cierra la auditoría y registra trazabilidad.

### 14.4 Roles DCL en MySQL y Usuarios RBAC en la Web
- **Roles DCL:** `rol_wms_admin`, `rol_wms_operador`, `rol_wms_auditor`, `rol_wms_consulta` (asignado a `'wms_web_lectura'@'localhost'`).
- **Usuarios Web (`usuario_sistema`):** `admin` / `admin123` (`ADMIN`) y `usuario` / `usuario123` (`USUARIO`), con hash `PBKDF2-HMAC-SHA256` (`260,000` iteraciones).
