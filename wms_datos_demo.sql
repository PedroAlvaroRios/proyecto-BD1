-- Datos demostrativos opcionales. Ejecutar después de wms_extension.sql.
-- Inserta registros identificados como DEMO sin cambiar el stock anterior.
USE mini_mundo_almacen;

INSERT IGNORE INTO cliente (nombre, nit, telefono, correo)
VALUES ('Cliente demostrativo WMS', 'DEMO-CLIENTE-001', '555-0199', 'demo@example.invalid');

INSERT INTO ubicacion
    (id_almacen, pasillo, estanteria, nivel, bin, codigo_barras)
SELECT 1, 'DEMO', 'A', '1', '01', 'WMS-DEMO-UBICACION-001'
WHERE EXISTS (SELECT 1 FROM almacen WHERE id_almacen = 1)
  AND NOT EXISTS (
      SELECT 1 FROM ubicacion WHERE codigo_barras = 'WMS-DEMO-UBICACION-001'
  );

INSERT INTO lote
    (id_producto, numero_lote, fecha_fabricacion, fecha_vencimiento, estado_calidad)
SELECT 1, 'WMS-DEMO-LOTE-001', CURRENT_DATE, DATE_ADD(CURRENT_DATE, INTERVAL 180 DAY), 'APROBADO'
WHERE EXISTS (SELECT 1 FROM producto WHERE id_producto = 1)
  AND NOT EXISTS (
      SELECT 1 FROM lote
      WHERE id_producto = 1 AND numero_lote = 'WMS-DEMO-LOTE-001'
  );

INSERT INTO inventario
    (id_almacen, id_ubicacion, id_producto, id_lote, id_estado, cantidad_existente)
SELECT 1, u.id_ubicacion, 1, l.id_lote, 1, 24
FROM ubicacion AS u
JOIN lote AS l
  ON l.id_producto = 1
 AND l.numero_lote = 'WMS-DEMO-LOTE-001'
WHERE u.codigo_barras = 'WMS-DEMO-UBICACION-001'
  AND NOT EXISTS (
      SELECT 1
      FROM inventario AS i
      WHERE i.id_ubicacion = u.id_ubicacion
        AND i.id_producto = 1
        AND i.id_lote = l.id_lote
        AND i.id_estado = 1
  );

INSERT INTO movimiento
    (tipo_movimiento, fecha, observacion, id_almacen, id_empleado)
SELECT 'ENTRADA', CURRENT_DATE, 'Movimiento demostrativo WMS', 1, 1
WHERE EXISTS (SELECT 1 FROM empleado WHERE id_empleado = 1 AND id_almacen = 1)
  AND NOT EXISTS (
      SELECT 1 FROM movimiento
      WHERE observacion = 'Movimiento demostrativo WMS'
        AND id_almacen = 1
  );

INSERT INTO detalle_movimiento
    (id_movimiento, id_producto, cantidad, valor_unitario, impuesto_pct)
SELECT m.id_movimiento, 1, 24, p.precio_unitario, 0
FROM movimiento AS m
JOIN producto AS p ON p.id_producto = 1
WHERE m.observacion = 'Movimiento demostrativo WMS'
  AND m.id_almacen = 1
  AND NOT EXISTS (
      SELECT 1 FROM detalle_movimiento AS d
      WHERE d.id_movimiento = m.id_movimiento AND d.id_producto = 1
  );

INSERT INTO documento_contable
    (tipo_documento, numero_documento, fecha_emision, fecha_vencimiento,
     estado, id_proveedor, id_movimiento, id_empleado_registro)
SELECT 'FACTURA DEMO', 'WMS-DEMO-0001', CURRENT_DATE,
       DATE_ADD(CURRENT_DATE, INTERVAL 30 DAY), 'EMITIDO', 1,
       m.id_movimiento, 1
FROM movimiento AS m
WHERE m.observacion = 'Movimiento demostrativo WMS'
  AND m.id_almacen = 1
  AND NOT EXISTS (
      SELECT 1 FROM documento_contable
      WHERE tipo_documento = 'FACTURA DEMO'
        AND numero_documento = 'WMS-DEMO-0001'
  );

INSERT INTO pago
    (id_documento, fecha_pago, monto, metodo_pago, referencia, id_empleado_registro)
SELECT dc.id_documento, CURRENT_DATE, 24.00, 'TRANSFERENCIA',
       'WMS-DEMO-PAGO-0001', 1
FROM documento_contable AS dc
WHERE dc.tipo_documento = 'FACTURA DEMO'
  AND dc.numero_documento = 'WMS-DEMO-0001'
  AND NOT EXISTS (
      SELECT 1 FROM pago WHERE referencia = 'WMS-DEMO-PAGO-0001'
  );

INSERT INTO documento_contable
    (tipo_documento, numero_documento, fecha_emision, fecha_vencimiento,
     estado, id_cliente, id_empleado_registro)
SELECT 'FACTURA DEMO', 'WMS-DEMO-0002', CURRENT_DATE,
       DATE_ADD(CURRENT_DATE, INTERVAL 15 DAY), 'EMITIDO', c.id_cliente, 1
FROM cliente AS c
WHERE c.nit = 'DEMO-CLIENTE-001'
  AND NOT EXISTS (
      SELECT 1 FROM documento_contable
      WHERE tipo_documento = 'FACTURA DEMO'
        AND numero_documento = 'WMS-DEMO-0002'
  );

INSERT INTO pago
    (id_documento, fecha_pago, monto, metodo_pago, referencia, id_empleado_registro)
SELECT dc.id_documento, CURRENT_DATE, 24.00, 'EFECTIVO',
       'WMS-DEMO-PAGO-0002', 1
FROM documento_contable AS dc
WHERE dc.tipo_documento = 'FACTURA DEMO'
  AND dc.numero_documento = 'WMS-DEMO-0002'
  AND NOT EXISTS (
      SELECT 1 FROM pago WHERE referencia = 'WMS-DEMO-PAGO-0002'
  );

INSERT INTO guia_despacho
    (id_documento, transportista, numero_guia_seguimiento, estado_envio,
     bultos, peso_kg, fecha_despacho, id_empleado_preparador)
SELECT dc.id_documento, 'Transportista demostrativo', 'WMS-DEMO-GUIA-0001',
       'PREPARANDO', 1, 1.250, NULL, 1
FROM documento_contable AS dc
WHERE dc.tipo_documento = 'FACTURA DEMO'
  AND dc.numero_documento = 'WMS-DEMO-0001'
  AND NOT EXISTS (
      SELECT 1 FROM guia_despacho
      WHERE id_documento = dc.id_documento
  );

INSERT INTO auditoria_inventario (tipo, estado, id_empleado_auditor)
SELECT 'CONTEO DEMO', 'DEMOSTRACION', 1
WHERE NOT EXISTS (
    SELECT 1 FROM auditoria_inventario
    WHERE tipo = 'CONTEO DEMO'
      AND estado = 'DEMOSTRACION'
      AND id_empleado_auditor = 1
);

INSERT INTO auditoria_inventario_detalle
    (id_auditoria, id_ubicacion, id_producto,
     cantidad_sistema, cantidad_fisica, diferencia)
SELECT ai.id_auditoria, u.id_ubicacion, i.id_producto,
       i.cantidad_existente, i.cantidad_existente - 1, -1
FROM auditoria_inventario AS ai
JOIN ubicacion AS u ON u.codigo_barras = 'WMS-DEMO-UBICACION-001'
JOIN inventario AS i
  ON i.id_ubicacion = u.id_ubicacion
 AND i.id_producto = 1
 AND i.id_estado = 1
JOIN lote AS l
  ON l.id_lote = i.id_lote
 AND l.numero_lote = 'WMS-DEMO-LOTE-001'
WHERE ai.tipo = 'CONTEO DEMO'
  AND ai.estado = 'DEMOSTRACION'
  AND ai.id_empleado_auditor = 1
  AND NOT EXISTS (
      SELECT 1 FROM auditoria_inventario_detalle AS aid
      WHERE aid.id_auditoria = ai.id_auditoria
        AND aid.id_ubicacion = u.id_ubicacion
        AND aid.id_producto = i.id_producto
  );

INSERT INTO log_historico
    (id_empleado, accion, tabla_afectada, id_registro_afectado, detalle_cambio)
SELECT 1, 'CARGA_DEMO', 'WMS', 'WMS-DEMO-0001',
       'Registros demostrativos para probar relaciones y consultas.'
WHERE NOT EXISTS (
    SELECT 1 FROM log_historico
    WHERE accion = 'CARGA_DEMO'
      AND tabla_afectada = 'WMS'
      AND id_registro_afectado = 'WMS-DEMO-0001'
);
