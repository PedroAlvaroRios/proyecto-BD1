-- ============================================================================
-- UNIVERSIDAD NUR - BASE DE DATOS I
-- Proyecto Semestral: Sistema de Gestión de Almacenes (WMS)
-- Archivo: sql/03_programabilidad_y_seguridad.sql
-- Motor: MySQL 8.0+
-- Descripción: Vistas, Triggers, Procedimientos Almacenados con TCL y Roles DCL.
-- ============================================================================

USE mini_mundo_almacen;

-- ============================================================================
-- SECCIÓN 1: VISTAS DE NEGOCIO (Abstracción de esquema normalizado)
-- ============================================================================

-- 1.1 Vista consolidada de inventario físico y lógico
CREATE OR REPLACE VIEW v_inventario_detallado AS
SELECT
    i.id_inventario,
    a.id_almacen,
    a.codigo AS codigo_almacen,
    a.nombre AS almacen,
    u.id_ubicacion,
    u.pasillo,
    u.estanteria,
    u.nivel,
    u.bin,
    u.codigo_barras,
    p.id_producto,
    p.sku,
    p.nombre AS producto,
    c.nombre AS categoria,
    l.id_lote,
    l.numero_lote,
    l.fecha_fabricacion,
    l.fecha_vencimiento,
    l.estado_calidad,
    es.id_estado,
    es.nombre AS estado_stock,
    es.permite_venta,
    i.cantidad_existente,
    ROUND(i.cantidad_existente * p.precio_unitario, 2) AS valor_inventario,
    i.fecha_actualizacion
FROM inventario AS i
JOIN ubicacion AS u ON u.id_ubicacion = i.id_ubicacion
JOIN almacen AS a ON a.id_almacen = u.id_almacen
JOIN lote AS l ON l.id_lote = i.id_lote
JOIN producto AS p ON p.id_producto = l.id_producto
JOIN categoria AS c ON c.id_categoria = p.id_categoria
JOIN estado_stock AS es ON es.id_estado = i.id_estado;

-- 1.2 Vista detallada de movimientos con almacén derivado del empleado
CREATE OR REPLACE VIEW v_movimientos_detallados AS
SELECT
    m.id_movimiento,
    m.tipo_movimiento,
    m.fecha_movimiento,
    m.observacion,
    a.id_almacen,
    a.nombre AS almacen,
    e.id_empleado,
    CONCAT(e.nombre, ' ', e.apellido) AS empleado_responsable,
    u.codigo_barras AS ubicacion_codigo,
    p.id_producto,
    p.sku,
    p.nombre AS producto,
    l.numero_lote,
    dm.cantidad,
    dm.valor_unitario,
    dm.impuesto_pct,
    ROUND(dm.cantidad * dm.valor_unitario, 2) AS subtotal_linea,
    ROUND(dm.cantidad * dm.valor_unitario * (1 + dm.impuesto_pct / 100), 2) AS total_linea
FROM movimiento AS m
JOIN empleado AS e ON e.id_empleado = m.id_empleado
JOIN almacen AS a ON a.id_almacen = e.id_almacen
JOIN detalle_movimiento AS dm ON dm.id_movimiento = m.id_movimiento
JOIN ubicacion AS u ON u.id_ubicacion = dm.id_ubicacion
JOIN lote AS l ON l.id_lote = dm.id_lote
JOIN producto AS p ON p.id_producto = l.id_producto;

-- 1.3 Vista de alertas de reposición por almacén y producto
CREATE OR REPLACE VIEW v_alertas_reorden AS
SELECT
    a.id_almacen,
    a.nombre AS almacen,
    p.id_producto,
    p.sku,
    p.nombre AS producto,
    r.stock_minimo,
    r.punto_reorden,
    r.stock_maximo,
    COALESCE(inv.stock_disponible, 0) AS stock_disponible,
    GREATEST(r.punto_reorden - COALESCE(inv.stock_disponible, 0), 0) AS deficit_reorden,
    GREATEST(r.stock_maximo - COALESCE(inv.stock_disponible, 0), 0) AS sugerido_compra
FROM regla_reorden AS r
JOIN almacen AS a ON a.id_almacen = r.id_almacen
JOIN producto AS p ON p.id_producto = r.id_producto
LEFT JOIN (
    SELECT
        u.id_almacen,
        l.id_producto,
        SUM(i.cantidad_existente) AS stock_disponible
    FROM inventario AS i
    JOIN ubicacion AS u ON u.id_ubicacion = i.id_ubicacion
    JOIN lote AS l ON l.id_lote = i.id_lote
    JOIN estado_stock AS es ON es.id_estado = i.id_estado
    WHERE es.permite_venta = TRUE
    GROUP BY u.id_almacen, l.id_producto
) AS inv
    ON inv.id_almacen = r.id_almacen
   AND inv.id_producto = r.id_producto
WHERE COALESCE(inv.stock_disponible, 0) <= r.punto_reorden;

-- 1.4 Vista de auditorías con diferencia calculada (evita redundancia 3FN)
CREATE OR REPLACE VIEW v_auditoria_diferencias AS
SELECT
    ai.id_auditoria,
    ai.fecha_auditoria,
    ai.tipo,
    ai.estado,
    a.nombre AS almacen,
    CONCAT(e.nombre, ' ', e.apellido) AS auditor,
    u.codigo_barras AS ubicacion,
    p.sku,
    p.nombre AS producto,
    l.numero_lote,
    aid.cantidad_sistema,
    aid.cantidad_fisica,
    (CAST(aid.cantidad_fisica AS SIGNED) - CAST(aid.cantidad_sistema AS SIGNED)) AS diferencia
FROM auditoria_inventario AS ai
JOIN almacen AS a ON a.id_almacen = ai.id_almacen
JOIN empleado AS e ON e.id_empleado = ai.id_empleado_auditor
JOIN auditoria_inventario_detalle AS aid ON aid.id_auditoria = ai.id_auditoria
JOIN ubicacion AS u ON u.id_ubicacion = aid.id_ubicacion
JOIN lote AS l ON l.id_lote = aid.id_lote
JOIN producto AS p ON p.id_producto = l.id_producto;

-- 1.5 Vista de estado de cuentas por documento contable
CREATE OR REPLACE VIEW v_estado_cuentas_documentos AS
SELECT
    dc.id_documento,
    dc.tipo_documento,
    dc.numero_documento,
    dc.fecha_emision,
    dc.fecha_vencimiento,
    dc.estado,
    COALESCE(pr.nombre, cl.nombre) AS contraparte,
    CASE
        WHEN dc.id_proveedor IS NOT NULL THEN 'PROVEEDOR'
        ELSE 'CLIENTE'
    END AS tipo_contraparte,
    dc.monto_total,
    COALESCE(SUM(pg.monto), 0.00) AS total_pagado,
    (dc.monto_total - COALESCE(SUM(pg.monto), 0.00)) AS saldo_pendiente
FROM documento_contable AS dc
LEFT JOIN proveedor AS pr ON pr.id_proveedor = dc.id_proveedor
LEFT JOIN cliente AS cl ON cl.id_cliente = dc.id_cliente
LEFT JOIN pago AS pg ON pg.id_documento = dc.id_documento
GROUP BY
    dc.id_documento, dc.tipo_documento, dc.numero_documento,
    dc.fecha_emision, dc.fecha_vencimiento, dc.estado,
    pr.nombre, cl.nombre, dc.id_proveedor, dc.monto_total;

-- 1.6 Vista alias bitacora sobre log_historico (trazabilidad de auditoría y RBAC)
CREATE OR REPLACE VIEW bitacora AS
SELECT
    lh.id_log AS id_bitacora,
    lh.fecha_hora,
    lh.id_empleado,
    CONCAT(e.nombre, ' ', e.apellido) AS empleado,
    lh.accion,
    lh.tabla_afectada,
    lh.id_registro_afectado,
    lh.detalle_cambio
FROM log_historico AS lh
LEFT JOIN empleado AS e ON e.id_empleado = lh.id_empleado;

-- ============================================================================
-- SECCIÓN 2: TRIGGERS DE INTEGRIDAD Y TRAZABILIDAD
-- ============================================================================

DELIMITER $$

-- 2.0 Validar contraparte única (proveedor XOR cliente) en documento_contable
DROP TRIGGER IF EXISTS trg_documento_bi_contraparte $$
CREATE TRIGGER trg_documento_bi_contraparte
BEFORE INSERT ON documento_contable
FOR EACH ROW
BEGIN
    IF NOT (
        (NEW.id_proveedor IS NOT NULL AND NEW.id_cliente IS NULL)
        OR (NEW.id_proveedor IS NULL AND NEW.id_cliente IS NOT NULL)
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El documento contable debe asociarse exclusivamente a un proveedor o a un cliente.';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_documento_bu_contraparte $$
CREATE TRIGGER trg_documento_bu_contraparte
BEFORE UPDATE ON documento_contable
FOR EACH ROW
BEGIN
    IF NOT (
        (NEW.id_proveedor IS NOT NULL AND NEW.id_cliente IS NULL)
        OR (NEW.id_proveedor IS NULL AND NEW.id_cliente IS NOT NULL)
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El documento contable debe asociarse exclusivamente a un proveedor o a un cliente.';
    END IF;
END $$

-- 2.1 Validar regla de negocio en lote antes de actualizar calidad
DROP TRIGGER IF EXISTS trg_lote_bu_validar_calidad $$
CREATE TRIGGER trg_lote_bu_validar_calidad
BEFORE UPDATE ON lote
FOR EACH ROW
BEGIN
    IF NEW.estado_calidad = 'APROBADO'
       AND NEW.fecha_vencimiento IS NOT NULL
       AND NEW.fecha_vencimiento < CURRENT_DATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'No se puede aprobar un lote cuya fecha de vencimiento ya caducó.';
    END IF;
END $$

-- 2.2 Actualizar inventario automáticamente y registrar bitácora al insertar detalle_movimiento
DROP TRIGGER IF EXISTS trg_detalle_movimiento_ai $$
CREATE TRIGGER trg_detalle_movimiento_ai
AFTER INSERT ON detalle_movimiento
FOR EACH ROW
BEGIN
    DECLARE v_tipo ENUM('ENTRADA', 'SALIDA', 'AJUSTE');
    DECLARE v_id_empleado INT UNSIGNED;
    DECLARE v_almacen_empleado INT UNSIGNED;
    DECLARE v_almacen_ubicacion INT UNSIGNED;
    DECLARE v_stock_actual INT UNSIGNED DEFAULT 0;

    SELECT m.tipo_movimiento, m.id_empleado, e.id_almacen
      INTO v_tipo, v_id_empleado, v_almacen_empleado
    FROM movimiento AS m
    JOIN empleado AS e ON e.id_empleado = m.id_empleado
    WHERE m.id_movimiento = NEW.id_movimiento;

    SELECT u.id_almacen
      INTO v_almacen_ubicacion
    FROM ubicacion AS u
    WHERE u.id_ubicacion = NEW.id_ubicacion;

    IF v_almacen_empleado <> v_almacen_ubicacion THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'La ubicación seleccionada no pertenece al almacén del empleado responsable.';
    END IF;

    IF v_tipo IN ('ENTRADA', 'AJUSTE') THEN
        INSERT INTO inventario (id_ubicacion, id_lote, id_estado, cantidad_existente)
        VALUES (NEW.id_ubicacion, NEW.id_lote, 1, NEW.cantidad) AS nuevo
        ON DUPLICATE KEY UPDATE
            cantidad_existente = inventario.cantidad_existente + nuevo.cantidad_existente;
    ELSEIF v_tipo = 'SALIDA' THEN
        SELECT COALESCE(SUM(cantidad_existente), 0)
          INTO v_stock_actual
        FROM inventario
        WHERE id_ubicacion = NEW.id_ubicacion
          AND id_lote = NEW.id_lote
          AND id_estado = 1;

        IF v_stock_actual < NEW.cantidad THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Stock disponible insuficiente en la ubicación y lote seleccionados.';
        END IF;

        UPDATE inventario
        SET cantidad_existente = cantidad_existente - NEW.cantidad
        WHERE id_ubicacion = NEW.id_ubicacion
          AND id_lote = NEW.id_lote
          AND id_estado = 1;
    END IF;

    INSERT INTO log_historico (id_empleado, accion, tabla_afectada, id_registro_afectado, detalle_cambio)
    VALUES (
        v_id_empleado,
        'MOVIMIENTO',
        'detalle_movimiento',
        CONCAT(NEW.id_movimiento, ':', NEW.id_ubicacion, ':', NEW.id_lote),
        CONCAT('Tipo=', v_tipo, ', Cantidad=', NEW.cantidad, ', ValorUnitario=', NEW.valor_unitario)
    );
END $$

-- 2.3 Validar antes de insertar un pago que el documento esté vigente y no exceda saldo
DROP TRIGGER IF EXISTS trg_pago_bi_validar $$
CREATE TRIGGER trg_pago_bi_validar
BEFORE INSERT ON pago
FOR EACH ROW
BEGIN
    DECLARE v_monto_total DECIMAL(12,2);
    DECLARE v_estado ENUM('EMITIDO', 'PAGADO_PARCIAL', 'PAGADO', 'ANULADO');
    DECLARE v_pagado_previo DECIMAL(12,2) DEFAULT 0.00;

    SELECT dc.monto_total, dc.estado
      INTO v_monto_total, v_estado
    FROM documento_contable AS dc
    WHERE dc.id_documento = NEW.id_documento;

    IF v_estado = 'ANULADO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'No se pueden registrar pagos sobre un documento ANULADO.';
    END IF;

    SELECT COALESCE(SUM(monto), 0.00)
      INTO v_pagado_previo
    FROM pago
    WHERE id_documento = NEW.id_documento;

    IF (v_pagado_previo + NEW.monto) > v_monto_total THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El monto del pago excede el saldo pendiente del documento contable.';
    END IF;
END $$

-- 2.4 Actualizar estado del documento contable después de registrar un pago
DROP TRIGGER IF EXISTS trg_pago_ai_actualizar_estado $$
CREATE TRIGGER trg_pago_ai_actualizar_estado
AFTER INSERT ON pago
FOR EACH ROW
BEGIN
    DECLARE v_monto_total DECIMAL(12,2);
    DECLARE v_total_pagado DECIMAL(12,2);

    SELECT monto_total INTO v_monto_total
    FROM documento_contable
    WHERE id_documento = NEW.id_documento;

    SELECT COALESCE(SUM(monto), 0.00) INTO v_total_pagado
    FROM pago
    WHERE id_documento = NEW.id_documento;

    UPDATE documento_contable
    SET estado = CASE
        WHEN v_total_pagado >= v_monto_total THEN 'PAGADO'
        WHEN v_total_pagado > 0 THEN 'PAGADO_PARCIAL'
        ELSE 'EMITIDO'
    END
    WHERE id_documento = NEW.id_documento;

    INSERT INTO log_historico (id_empleado, accion, tabla_afectada, id_registro_afectado, detalle_cambio)
    VALUES (
        NEW.id_empleado_registro,
        'INSERT',
        'pago',
        CAST(NEW.id_pago AS CHAR),
        CONCAT('Pago de ', NEW.monto, ' aplicado al documento ', NEW.id_documento)
    );
END $$

DELIMITER ;

-- ============================================================================
-- SECCIÓN 3: PROCEDIMIENTOS ALMACENADOS CON TRANSACCIONES (TCL)
-- ============================================================================

DELIMITER $$

-- 3.1 Registrar movimiento de almacén completo (cabecera + línea) con TCL
DROP PROCEDURE IF EXISTS sp_registrar_movimiento_simple $$
CREATE PROCEDURE sp_registrar_movimiento_simple(
    IN p_tipo_movimiento ENUM('ENTRADA', 'SALIDA', 'AJUSTE'),
    IN p_id_empleado INT UNSIGNED,
    IN p_id_ubicacion BIGINT UNSIGNED,
    IN p_id_lote BIGINT UNSIGNED,
    IN p_cantidad INT UNSIGNED,
    IN p_valor_unitario DECIMAL(12,2),
    IN p_impuesto_pct DECIMAL(5,2),
    IN p_observacion VARCHAR(255),
    OUT p_id_movimiento_out BIGINT UNSIGNED
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        INSERT INTO movimiento (tipo_movimiento, observacion, id_empleado)
        VALUES (p_tipo_movimiento, p_observacion, p_id_empleado);

        SET p_id_movimiento_out = LAST_INSERT_ID();
        SAVEPOINT sp_despues_cabecera;

        INSERT INTO detalle_movimiento (
            id_movimiento, id_ubicacion, id_lote, cantidad, valor_unitario, impuesto_pct
        ) VALUES (
            p_id_movimiento_out, p_id_ubicacion, p_id_lote, p_cantidad, p_valor_unitario, p_impuesto_pct
        );
    COMMIT;
END $$

-- 3.2 Registrar pago contable con bloqueo de fila (FOR UPDATE) y TCL
DROP PROCEDURE IF EXISTS sp_registrar_pago_documento $$
CREATE PROCEDURE sp_registrar_pago_documento(
    IN p_id_documento BIGINT UNSIGNED,
    IN p_fecha_pago DATE,
    IN p_monto DECIMAL(12,2),
    IN p_metodo_pago ENUM('EFECTIVO', 'TRANSFERENCIA', 'TARJETA', 'CHEQUE'),
    IN p_referencia VARCHAR(100),
    IN p_id_empleado INT UNSIGNED
)
BEGIN
    DECLARE v_estado_actual ENUM('EMITIDO', 'PAGADO_PARCIAL', 'PAGADO', 'ANULADO');

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        SELECT estado INTO v_estado_actual
        FROM documento_contable
        WHERE id_documento = p_id_documento
        FOR UPDATE;

        IF v_estado_actual IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'El documento contable especificado no existe.';
        END IF;

        IF v_estado_actual = 'PAGADO' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'El documento ya se encuentra completamente pagado.';
        END IF;

        INSERT INTO pago (
            id_documento, fecha_pago, monto, metodo_pago, referencia, id_empleado_registro
        ) VALUES (
            p_id_documento, p_fecha_pago, p_monto, p_metodo_pago, p_referencia, p_id_empleado
        );
    COMMIT;
END $$

-- 3.3 Cerrar auditoría física y registrar trazabilidad en bitácora con SAVEPOINT
DROP PROCEDURE IF EXISTS sp_cerrar_auditoria_inventario $$
CREATE PROCEDURE sp_cerrar_auditoria_inventario(
    IN p_id_auditoria BIGINT UNSIGNED,
    IN p_id_empleado_cierre INT UNSIGNED
)
BEGIN
    DECLARE v_estado ENUM('ABIERTA', 'EN_PROCESO', 'CERRADA', 'ANULADA');
    DECLARE v_total_diferencia BIGINT DEFAULT 0;
    DECLARE v_items_contados INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        SELECT estado INTO v_estado
        FROM auditoria_inventario
        WHERE id_auditoria = p_id_auditoria
        FOR UPDATE;

        IF v_estado IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'La auditoría indicada no existe.';
        END IF;

        IF v_estado NOT IN ('ABIERTA', 'EN_PROCESO') THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Solo pueden cerrarse auditorías en estado ABIERTA o EN_PROCESO.';
        END IF;

        SELECT
            COUNT(*),
            COALESCE(SUM(ABS(CAST(cantidad_fisica AS SIGNED) - CAST(cantidad_sistema AS SIGNED))), 0)
          INTO v_items_contados, v_total_diferencia
        FROM auditoria_inventario_detalle
        WHERE id_auditoria = p_id_auditoria;

        IF v_items_contados = 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'No se puede cerrar una auditoría sin líneas de conteo registradas.';
        END IF;

        SAVEPOINT sp_antes_cierre;

        UPDATE auditoria_inventario
        SET estado = 'CERRADA'
        WHERE id_auditoria = p_id_auditoria;

        INSERT INTO log_historico (id_empleado, accion, tabla_afectada, id_registro_afectado, detalle_cambio)
        VALUES (
            p_id_empleado_cierre,
            'AUDITORIA',
            'auditoria_inventario',
            CAST(p_id_auditoria AS CHAR),
            CONCAT('Auditoría cerrada. Ítems contados=', v_items_contados, ', Diferencia absoluta=', v_total_diferencia)
        );
    COMMIT;
END $$

DELIMITER ;

-- ============================================================================
-- SECCIÓN 4: SEGURIDAD DE ACCESO (DCL - Roles y Privilegios RBAC)
-- ============================================================================

CREATE ROLE IF NOT EXISTS
    'rol_wms_admin',
    'rol_wms_operador',
    'rol_wms_auditor',
    'rol_wms_consulta';

-- Rol Administrador: control total sobre el esquema mini_mundo_almacen
GRANT ALL PRIVILEGES ON mini_mundo_almacen.* TO 'rol_wms_admin';

-- Rol Operador de Almacén: lectura de catálogos, registro operativo y ejecución de SPs
GRANT SELECT ON mini_mundo_almacen.* TO 'rol_wms_operador';
GRANT INSERT, UPDATE ON mini_mundo_almacen.movimiento TO 'rol_wms_operador';
GRANT INSERT ON mini_mundo_almacen.detalle_movimiento TO 'rol_wms_operador';
GRANT INSERT, UPDATE ON mini_mundo_almacen.lote TO 'rol_wms_operador';
GRANT INSERT, UPDATE ON mini_mundo_almacen.guia_despacho TO 'rol_wms_operador';
GRANT EXECUTE ON PROCEDURE mini_mundo_almacen.sp_registrar_movimiento_simple TO 'rol_wms_operador';

-- Rol Auditor: lectura general, registro de conteos de auditoría y cierre controlado
GRANT SELECT ON mini_mundo_almacen.* TO 'rol_wms_auditor';
GRANT INSERT, UPDATE ON mini_mundo_almacen.auditoria_inventario TO 'rol_wms_auditor';
GRANT INSERT, UPDATE ON mini_mundo_almacen.auditoria_inventario_detalle TO 'rol_wms_auditor';
GRANT EXECUTE ON PROCEDURE mini_mundo_almacen.sp_cerrar_auditoria_inventario TO 'rol_wms_auditor';

-- Rol Consulta (ideal para el explorador web de solo lectura)
GRANT SELECT ON mini_mundo_almacen.* TO 'rol_wms_consulta';

-- Usuario de aplicación de solo lectura sugerido para el explorador web (local):
CREATE USER IF NOT EXISTS 'wms_web_lectura'@'localhost'
    IDENTIFIED BY 'CambiarClaveSegura_2026!';
GRANT 'rol_wms_consulta' TO 'wms_web_lectura'@'localhost';
SET DEFAULT ROLE 'rol_wms_consulta' TO 'wms_web_lectura'@'localhost';
