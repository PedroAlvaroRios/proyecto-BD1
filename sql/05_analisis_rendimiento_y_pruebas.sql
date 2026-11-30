-- ============================================================================
-- UNIVERSIDAD NUR - BASE DE DATOS I
-- Proyecto Semestral: Sistema de Gestión de Almacenes (WMS)
-- Archivo: sql/05_analisis_rendimiento_y_pruebas.sql
-- Motor: MySQL 8.0+
-- Descripción: Análisis de rendimiento (EXPLAIN, SHOW STATUS, PERFORMANCE_SCHEMA)
--              y casos de prueba de integridad referencial, dominio y TCL.
-- ============================================================================

USE mini_mundo_almacen;

-- ============================================================================
-- SECCIÓN 1: ANÁLISIS DE PLANES DE EJECUCIÓN (EXPLAIN / EXPLAIN ANALYZE)
-- ============================================================================

-- 1.1 Plan de ejecución para consulta crítica FEFO (usa IDX_lote_vencimiento e índices FK)
EXPLAIN
SELECT
    a.nombre AS almacen,
    p.sku,
    p.nombre AS producto,
    l.numero_lote,
    l.fecha_vencimiento,
    u.codigo_barras,
    i.cantidad_existente
FROM inventario AS i
JOIN ubicacion AS u ON u.id_ubicacion = i.id_ubicacion
JOIN almacen AS a ON a.id_almacen = u.id_almacen
JOIN lote AS l ON l.id_lote = i.id_lote
JOIN producto AS p ON p.id_producto = l.id_producto
JOIN estado_stock AS es ON es.id_estado = i.id_estado
WHERE es.permite_venta = TRUE
  AND i.cantidad_existente > 0
  AND l.estado_calidad = 'APROBADO'
  AND l.fecha_vencimiento >= CURDATE()
ORDER BY l.fecha_vencimiento ASC;

-- 1.2 Medición real de tiempos y filas escaneadas (MySQL 8.0.18+)
EXPLAIN ANALYZE
SELECT
    p.sku,
    p.nombre,
    SUM(dm.cantidad) AS total_unidades
FROM producto AS p
JOIN lote AS l ON l.id_producto = p.id_producto
JOIN detalle_movimiento AS dm ON dm.id_lote = l.id_lote
GROUP BY p.id_producto, p.sku, p.nombre
ORDER BY total_unidades DESC
LIMIT 10;

-- 1.3 Plan de ejecución sobre vista de alertas de reorden
EXPLAIN
SELECT * FROM v_alertas_reorden;

-- ============================================================================
-- SECCIÓN 2: MONITOREO DE ÍNDICES, SHOW STATUS Y PERFORMANCE_SCHEMA
-- ============================================================================

-- 2.1 Verificación de índices explícitos en tablas críticas
SHOW INDEX FROM inventario;
SHOW INDEX FROM detalle_movimiento;
SHOW INDEX FROM documento_contable;

-- 2.2 Métricas de sesión / servidor sobre lecturas por índice y tablas temporales
SHOW STATUS LIKE 'Handler_read%';
SHOW STATUS LIKE 'Created_tmp%';
SHOW STATUS LIKE 'Select_scan';

-- 2.3 Top 10 sentencias SQL por tiempo acumulado en PERFORMANCE_SCHEMA
SELECT
    SCHEMA_NAME AS esquema,
    LEFT(DIGEST_TEXT, 100) AS sentencia_resumen,
    COUNT_STAR AS ejecuciones,
    ROUND(SUM_TIMER_WAIT / 1000000000, 3) AS tiempo_total_ms,
    ROUND(AVG_TIMER_WAIT / 1000000000, 3) AS tiempo_promedio_ms,
    SUM_ROWS_EXAMINED AS filas_examinadas,
    SUM_ROWS_SENT AS filas_devueltas
FROM performance_schema.events_statements_summary_by_digest
WHERE SCHEMA_NAME = 'mini_mundo_almacen'
ORDER BY SUM_TIMER_WAIT DESC
LIMIT 10;

-- ============================================================================
-- SECCIÓN 3: PRUEBAS DE INTEGRIDAD Y TRANSACCIONALIDAD (TCL + TRIGGERS)
-- ============================================================================

-- 3.1 Prueba válida transaccional: registrar una entrada de 10 unidades mediante SP
SET @nuevo_mov_id = 0;
CALL sp_registrar_movimiento_simple(
    'ENTRADA',
    2,          -- Empleado Luis García (Almacén Central = 1)
    1,          -- Ubicación UBI-CEN-A01-N1-B01 (Almacén Central = 1)
    1,          -- Lote L-AGU-2026-01
    10,         -- Cantidad
    0.45,       -- Valor unitario
    13.00,      -- Impuesto %
    'Prueba transaccional automatizada de ingreso',
    @nuevo_mov_id
);

SELECT @nuevo_mov_id AS id_movimiento_creado;

-- Verificar que el inventario y la bitácora reflejan la transacción
SELECT * FROM v_inventario_detallado WHERE id_ubicacion = 1 AND id_lote = 1;
SELECT * FROM log_historico ORDER BY id_log DESC LIMIT 3;

-- 3.2 Prueba válida de cierre de auditoría abierta con SAVEPOINT (idempotente)
INSERT INTO auditoria_inventario (tipo, estado, observacion, id_almacen, id_empleado_auditor)
VALUES ('ALEATORIA', 'ABIERTA', 'Auditoría de prueba automatizada TCL', 3, 5);

SET @auditoria_prueba_id = LAST_INSERT_ID();

INSERT INTO auditoria_inventario_detalle (id_auditoria, id_ubicacion, id_lote, cantidad_sistema, cantidad_fisica)
VALUES (@auditoria_prueba_id, 8, 10, 4, 4);

CALL sp_cerrar_auditoria_inventario(@auditoria_prueba_id, 5);
SELECT id_auditoria, estado, observacion FROM auditoria_inventario WHERE id_auditoria = @auditoria_prueba_id;

-- ============================================================================
-- SECCIÓN 4: CASOS NEGATIVOS (BLOQUEADOS POR RESTRICCIONES Y TRIGGERS)
-- Descomentar individualmente para comprobar el rechazo controlado de MySQL 8.
-- ============================================================================

-- [PRUEBA CHECK-1] Capacidad negativa en almacén (bloqueado por chk_almacen_capacidad):
-- INSERT INTO almacen (codigo, nombre, direccion, capacidad_m2)
-- VALUES ('ALM-ERR', 'Almacén Inválido', 'Dir 1', -50.00);

-- [PRUEBA CHECK-2] Precio unitario cero o negativo (bloqueado por chk_producto_precio):
-- INSERT INTO producto (sku, nombre, precio_unitario, id_categoria)
-- VALUES ('SKU-ERR', 'Producto Gratis', 0.00, 1);

-- [PRUEBA CHECK-3] Regla de reorden incoherente (bloqueado por chk_regla_reorden_niveles):
-- INSERT INTO regla_reorden (id_almacen, id_producto, stock_minimo, punto_reorden, stock_maximo)
-- VALUES (1, 99, 50, 20, 10);

-- [PRUEBA TRIGGER-4] Documento contable con proveedor Y cliente simultáneos (bloqueado por trg_documento_bi_contraparte):
-- INSERT INTO documento_contable (tipo_documento, numero_documento, fecha_emision, monto_total, id_proveedor, id_cliente, id_empleado_registro)
-- VALUES ('FACTURA_VENTA', 'FV-ERR-01', CURDATE(), 100.00, 1, 1, 1);

-- [PRUEBA UNIQUE-1] NIT duplicado en proveedor (bloqueado por uq_proveedor_nit):
-- INSERT INTO proveedor (nombre, nit, telefono, direccion)
-- VALUES ('Clon', 'NIT-100001', '555-9999', 'Otra dir');

-- [PRUEBA FK-1] Producto con categoría inexistente (bloqueado por fk_producto_categoria):
-- INSERT INTO producto (sku, nombre, precio_unitario, id_categoria)
-- VALUES ('SKU-FK-ERR', 'Sin Categoría', 5.00, 9999);

-- [PRUEBA TRIGGER-1] Salida mayor al stock disponible (bloqueado por trg_detalle_movimiento_ai + ROLLBACK):
-- CALL sp_registrar_movimiento_simple('SALIDA', 2, 1, 1, 999999, 0.75, 13.00, 'Debe fallar por stock', @err_id);

-- [PRUEBA TRIGGER-2] Empleado de Almacén Norte intentando mover stock en ubicación de Almacén Central:
-- CALL sp_registrar_movimiento_simple('ENTRADA', 3, 1, 1, 5, 0.45, 13.00, 'Debe fallar por almacén distinto', @err_id2);

-- [PRUEBA TRIGGER-3] Pago que excede el saldo pendiente de un documento (bloqueado por trg_pago_bi_validar):
-- CALL sp_registrar_pago_documento(4, CURDATE(), 9999.00, 'EFECTIVO', 'ERR-SOBREPAGO', 5);
