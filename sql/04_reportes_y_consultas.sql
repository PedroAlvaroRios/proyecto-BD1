-- ============================================================================
-- UNIVERSIDAD NUR - BASE DE DATOS I
-- Proyecto Semestral: Sistema de Gestión de Almacenes (WMS)
-- Archivo: sql/04_reportes_y_consultas.sql
-- Motor: MySQL 8.0+
-- Descripción: Consultas operativas, analíticas y reportes complejos.
--              Los marcadores -- @tab: organizan las pestañas de la interfaz web.
-- ============================================================================

USE mini_mundo_almacen;

-- @tab: Resumen del sistema
SELECT 'Almacenes' AS entidad, COUNT(*) AS registros FROM almacen
UNION ALL SELECT 'Sectores', COUNT(*) FROM sector
UNION ALL SELECT 'Empleados', COUNT(*) FROM empleado
UNION ALL SELECT 'Ubicaciones físicas', COUNT(*) FROM ubicacion
UNION ALL SELECT 'Productos', COUNT(*) FROM producto
UNION ALL SELECT 'Relaciones Producto-Proveedor', COUNT(*) FROM producto_proveedor
UNION ALL SELECT 'Lotes', COUNT(*) FROM lote
UNION ALL SELECT 'Registros de inventario', COUNT(*) FROM inventario
UNION ALL SELECT 'Movimientos', COUNT(*) FROM movimiento
UNION ALL SELECT 'Documentos contables', COUNT(*) FROM documento_contable
UNION ALL SELECT 'Pagos', COUNT(*) FROM pago
UNION ALL SELECT 'Transportistas', COUNT(*) FROM transportista
UNION ALL SELECT 'Guías de despacho', COUNT(*) FROM guia_despacho
UNION ALL SELECT 'Auditorías', COUNT(*) FROM auditoria_inventario
ORDER BY entidad;

-- @tab: Catálogo y proveedores (N:M)
SELECT
    p.id_producto,
    p.sku,
    p.nombre AS producto,
    p.unidad_medida,
    c.nombre AS categoria,
    pr.nombre AS proveedor,
    pp.costo_compra,
    p.precio_unitario AS precio_venta,
    ROUND(p.precio_unitario - pp.costo_compra, 2) AS margen_unitario,
    pp.tiempo_entrega_dias,
    IF(pp.es_principal = TRUE, 'PRINCIPAL', 'ALTERNATIVO') AS tipo_proveedor
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
JOIN producto_proveedor AS pp ON pp.id_producto = p.id_producto
JOIN proveedor AS pr ON pr.id_proveedor = pp.id_proveedor
WHERE p.activo = TRUE
ORDER BY c.nombre, p.nombre, pp.es_principal DESC;

-- @tab: Personal por sector y almacén
SELECT
    s.nombre AS sector,
    e.codigo_empleado,
    CONCAT(e.nombre, ' ', e.apellido) AS empleado,
    e.cargo,
    e.telefono,
    e.correo,
    a.nombre AS almacen,
    DATEDIFF(CURDATE(), e.fecha_ingreso) AS dias_antiguedad
FROM empleado AS e
JOIN sector AS s ON s.id_sector = e.id_sector
JOIN almacen AS a ON a.id_almacen = e.id_almacen
WHERE e.activo = TRUE
ORDER BY s.nombre, a.nombre, e.apellido, e.nombre;

-- @tab: Ubicaciones físicas
SELECT
    a.codigo AS codigo_almacen,
    a.nombre AS almacen,
    u.id_ubicacion,
    u.pasillo,
    u.estanteria,
    u.nivel,
    u.bin,
    u.codigo_barras,
    IF(u.activa = TRUE, 'ACTIVA', 'INACTIVA') AS estado_ubicacion
FROM ubicacion AS u
JOIN almacen AS a ON a.id_almacen = u.id_almacen
ORDER BY a.nombre, u.pasillo, u.estanteria, u.nivel, u.bin;

-- @tab: Inventario por ubicación (Vista)
SELECT
    almacen,
    pasillo,
    estanteria,
    nivel,
    bin,
    sku,
    producto,
    numero_lote,
    fecha_vencimiento,
    estado_stock,
    permite_venta,
    cantidad_existente,
    valor_inventario
FROM v_inventario_detallado
ORDER BY almacen, pasillo, estanteria, producto;

-- @tab: Lotes y vencimientos
SELECT
    p.sku,
    p.nombre AS producto,
    l.numero_lote,
    l.fecha_fabricacion,
    l.fecha_vencimiento,
    l.estado_calidad,
    DATEDIFF(l.fecha_vencimiento, CURDATE()) AS dias_restantes,
    COALESCE(SUM(i.cantidad_existente), 0) AS unidades_en_inventario
FROM lote AS l
JOIN producto AS p ON p.id_producto = l.id_producto
LEFT JOIN inventario AS i ON i.id_lote = l.id_lote
GROUP BY
    p.id_producto, p.sku, p.nombre, l.id_lote, l.numero_lote,
    l.fecha_fabricacion, l.fecha_vencimiento, l.estado_calidad
ORDER BY l.fecha_vencimiento, p.nombre;

-- @tab: Alerta de stock crítico
SELECT
    almacen,
    sku,
    producto,
    stock_minimo,
    punto_reorden,
    stock_maximo,
    stock_disponible,
    deficit_reorden,
    sugerido_compra
FROM v_alertas_reorden
ORDER BY deficit_reorden DESC, almacen, producto;

-- @tab: Picking FEFO
SELECT
    a.nombre AS almacen,
    p.sku,
    p.nombre AS producto,
    l.numero_lote,
    l.fecha_vencimiento,
    DATEDIFF(l.fecha_vencimiento, CURDATE()) AS dias_para_vencer,
    u.pasillo,
    u.estanteria,
    u.nivel,
    u.bin,
    i.cantidad_existente,
    es.nombre AS estado_stock
FROM inventario AS i
JOIN ubicacion AS u ON u.id_ubicacion = i.id_ubicacion
JOIN almacen AS a ON a.id_almacen = u.id_almacen
JOIN lote AS l ON l.id_lote = i.id_lote
JOIN producto AS p ON p.id_producto = l.id_producto
JOIN estado_stock AS es ON es.id_estado = i.id_estado
WHERE es.permite_venta = TRUE
  AND i.cantidad_existente > 0
  AND l.estado_calidad = 'APROBADO'
  AND l.fecha_vencimiento IS NOT NULL
  AND l.fecha_vencimiento >= CURDATE()
ORDER BY l.fecha_vencimiento ASC, p.nombre, u.pasillo, u.estanteria, u.nivel, u.bin;

-- @tab: Movimientos y detalle
SELECT
    id_movimiento,
    fecha_movimiento,
    tipo_movimiento,
    almacen,
    empleado_responsable,
    ubicacion_codigo,
    sku,
    producto,
    numero_lote,
    cantidad,
    valor_unitario,
    impuesto_pct,
    subtotal_linea,
    total_linea
FROM v_movimientos_detallados
ORDER BY fecha_movimiento DESC, id_movimiento DESC;

-- @tab: Documentos y estado de cuenta
SELECT
    id_documento,
    tipo_documento,
    numero_documento,
    fecha_emision,
    fecha_vencimiento,
    estado,
    tipo_contraparte,
    contraparte,
    monto_total,
    total_pagado,
    saldo_pendiente
FROM v_estado_cuentas_documentos
ORDER BY fecha_emision DESC, id_documento DESC;

-- @tab: Despachos y transportistas
SELECT
    g.id_guia,
    dc.numero_documento,
    t.nombre AS transportista,
    t.telefono AS telefono_transportista,
    g.numero_guia_seguimiento,
    g.estado_envio,
    g.bultos,
    g.peso_kg,
    g.fecha_despacho,
    CONCAT(e.nombre, ' ', e.apellido) AS preparado_por
FROM guia_despacho AS g
JOIN documento_contable AS dc ON dc.id_documento = g.id_documento
JOIN transportista AS t ON t.id_transportista = g.id_transportista
JOIN empleado AS e ON e.id_empleado = g.id_empleado_preparador
ORDER BY g.fecha_despacho DESC, g.id_guia DESC;

-- @tab: Auditorías de inventario
SELECT
    id_auditoria,
    fecha_auditoria,
    tipo,
    estado,
    almacen,
    auditor,
    ubicacion,
    sku,
    producto,
    numero_lote,
    cantidad_sistema,
    cantidad_fisica,
    diferencia,
    CASE
        WHEN diferencia = 0 THEN 'CUADRADO'
        WHEN diferencia < 0 THEN 'FALTANTE'
        ELSE 'SOBRANTE'
    END AS resultado_conteo
FROM v_auditoria_diferencias
ORDER BY fecha_auditoria DESC, id_auditoria, sku;

-- @tab: Comprobación de integridad referencial
SELECT 'empleados sin almacén' AS verificacion, COUNT(*) AS inconsistencias
FROM empleado AS e LEFT JOIN almacen AS a ON a.id_almacen = e.id_almacen
WHERE a.id_almacen IS NULL
UNION ALL
SELECT 'empleados sin sector', COUNT(*)
FROM empleado AS e LEFT JOIN sector AS s ON s.id_sector = e.id_sector
WHERE s.id_sector IS NULL
UNION ALL
SELECT 'productos sin categoría', COUNT(*)
FROM producto AS p LEFT JOIN categoria AS c ON c.id_categoria = p.id_categoria
WHERE c.id_categoria IS NULL
UNION ALL
SELECT 'productos sin proveedor asignado', COUNT(*)
FROM producto AS p LEFT JOIN producto_proveedor AS pp ON pp.id_producto = p.id_producto
WHERE pp.id_producto IS NULL
UNION ALL
SELECT 'movimientos con ubicación de otro almacén', COUNT(*)
FROM detalle_movimiento AS dm
JOIN movimiento AS m ON m.id_movimiento = dm.id_movimiento
JOIN empleado AS e ON e.id_empleado = m.id_empleado
JOIN ubicacion AS u ON u.id_ubicacion = dm.id_ubicacion
WHERE e.id_almacen <> u.id_almacen;

-- @tab: Metadatos del sistema y diccionario
SELECT
    DATABASE() AS base_datos,
    VERSION() AS version_mysql,
    CURRENT_USER() AS usuario_conectado,
    CURRENT_TIMESTAMP() AS fecha_consulta;

SELECT
    c.table_name AS tabla,
    c.ordinal_position AS posicion,
    c.column_name AS columna,
    c.column_type AS tipo_dato,
    c.is_nullable AS admite_null,
    c.column_key AS tipo_clave,
    c.column_default AS valor_predeterminado
FROM information_schema.columns AS c
WHERE c.table_schema = DATABASE()
  AND c.table_name NOT LIKE 'v_%'
ORDER BY c.table_name, c.ordinal_position;

-- @tab: Claves foráneas e índices
SELECT
    k.table_name AS tabla,
    k.column_name AS columna,
    k.constraint_name AS nombre_relacion,
    k.referenced_table_name AS tabla_referenciada,
    k.referenced_column_name AS columna_referenciada
FROM information_schema.key_column_usage AS k
WHERE k.table_schema = DATABASE()
  AND k.referenced_table_name IS NOT NULL
ORDER BY k.table_name, k.constraint_name, k.ordinal_position;

-- @tab: Búsqueda por múltiples criterios
SELECT
    p.id_producto,
    p.sku,
    p.nombre,
    p.precio_unitario,
    c.nombre AS categoria,
    pr.nombre AS proveedor_principal
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
JOIN producto_proveedor AS pp
    ON pp.id_producto = p.id_producto AND pp.es_principal = TRUE
JOIN proveedor AS pr ON pr.id_proveedor = pp.id_proveedor
WHERE p.activo = TRUE
  AND p.precio_unitario BETWEEN 1.00 AND 5.00
  AND c.id_categoria = 1
  AND p.nombre LIKE '%Agua%'
ORDER BY p.precio_unitario ASC, p.nombre ASC;

-- @tab: Registros activos e inactivos
SELECT
    p.id_producto,
    p.sku,
    p.nombre,
    p.precio_unitario,
    c.nombre AS categoria,
    IF(p.activo = TRUE, 'ACTIVO', 'INACTIVO') AS estado
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
WHERE p.activo = TRUE
ORDER BY p.nombre;

SELECT
    p.id_producto,
    p.sku,
    p.nombre,
    p.precio_unitario,
    c.nombre AS categoria,
    IF(p.activo = TRUE, 'ACTIVO', 'INACTIVO') AS estado
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
WHERE p.activo = FALSE
ORDER BY p.nombre;

-- @tab: Funciones agregadas por categoría
SELECT
    c.nombre AS categoria,
    COUNT(DISTINCT p.id_producto) AS total_productos,
    ROUND(AVG(p.precio_unitario), 2) AS precio_promedio,
    MAX(p.precio_unitario) AS precio_mayor,
    MIN(p.precio_unitario) AS precio_menor,
    COALESCE(SUM(i.cantidad_existente), 0) AS unidades_en_stock,
    ROUND(COALESCE(SUM(i.cantidad_existente * p.precio_unitario), 0), 2) AS valor_total_stock
FROM categoria AS c
JOIN producto AS p ON p.id_categoria = c.id_categoria
LEFT JOIN lote AS l ON l.id_producto = p.id_producto
LEFT JOIN inventario AS i ON i.id_lote = l.id_lote
GROUP BY c.id_categoria, c.nombre
HAVING total_productos > 0
ORDER BY valor_total_stock DESC, c.nombre;

-- @tab: Funciones de fecha y período
SELECT
    m.id_movimiento,
    m.fecha_movimiento,
    YEAR(m.fecha_movimiento) AS anio,
    MONTH(m.fecha_movimiento) AS mes,
    DATE_FORMAT(m.fecha_movimiento, '%Y-%m') AS periodo,
    DATEDIFF(CURDATE(), DATE(m.fecha_movimiento)) AS dias_transcurridos,
    m.tipo_movimiento,
    a.nombre AS almacen
FROM movimiento AS m
JOIN empleado AS e ON e.id_empleado = m.id_empleado
JOIN almacen AS a ON a.id_almacen = e.id_almacen
WHERE m.fecha_movimiento >= DATE_SUB(CURDATE(), INTERVAL 365 DAY)
ORDER BY m.fecha_movimiento DESC;

-- @tab: Subconsulta y CTE de rotación (Top 10)
WITH rotacion_productos AS (
    SELECT
        p.id_producto,
        p.sku,
        p.nombre,
        p.precio_unitario,
        COUNT(DISTINCT dm.id_movimiento) AS numero_movimientos,
        SUM(dm.cantidad) AS unidades_movidas,
        ROUND(SUM(dm.cantidad * dm.valor_unitario), 2) AS monto_movido
    FROM producto AS p
    JOIN lote AS l ON l.id_producto = p.id_producto
    JOIN detalle_movimiento AS dm ON dm.id_lote = l.id_lote
    GROUP BY p.id_producto, p.sku, p.nombre, p.precio_unitario
)
SELECT
    rp.id_producto,
    rp.sku,
    rp.nombre,
    rp.numero_movimientos,
    rp.unidades_movidas,
    rp.monto_movido,
    CASE
        WHEN rp.unidades_movidas >= 100 THEN 'ALTA ROTACION'
        WHEN rp.unidades_movidas >= 30 THEN 'MEDIA ROTACION'
        ELSE 'BAJA ROTACION'
    END AS clasificacion_abc
FROM rotacion_productos AS rp
WHERE rp.unidades_movidas >= (
    SELECT AVG(sub.unidades)
    FROM (
        SELECT SUM(dm2.cantidad) AS unidades
        FROM lote AS l2
        JOIN detalle_movimiento AS dm2 ON dm2.id_lote = l2.id_lote
        GROUP BY l2.id_producto
    ) AS sub
)
ORDER BY rp.unidades_movidas DESC, rp.nombre ASC
LIMIT 10;

-- @tab: Reporte resumido por almacén
SELECT
    a.id_almacen,
    a.codigo,
    a.nombre AS almacen,
    COUNT(DISTINCT l.id_producto) AS productos_distintos,
    COALESCE(SUM(i.cantidad_existente), 0) AS stock_total,
    COALESCE(SUM(CASE WHEN es.permite_venta = TRUE THEN i.cantidad_existente ELSE 0 END), 0) AS stock_vendible,
    COALESCE(SUM(CASE WHEN es.permite_venta = FALSE THEN i.cantidad_existente ELSE 0 END), 0) AS stock_retenido,
    ROUND(COALESCE(SUM(i.cantidad_existente * p.precio_unitario), 0), 2) AS valorizacion_total
FROM almacen AS a
LEFT JOIN ubicacion AS u ON u.id_almacen = a.id_almacen
LEFT JOIN inventario AS i ON i.id_ubicacion = u.id_ubicacion
LEFT JOIN estado_stock AS es ON es.id_estado = i.id_estado
LEFT JOIN lote AS l ON l.id_lote = i.id_lote
LEFT JOIN producto AS p ON p.id_producto = l.id_producto
GROUP BY a.id_almacen, a.codigo, a.nombre
ORDER BY stock_total DESC;

-- @tab: Reporte de alertas WMS consolidado
SELECT
    almacen,
    sku,
    producto,
    punto_reorden,
    stock_minimo,
    stock_disponible AS stock_actual,
    deficit_reorden AS cantidad_alerta,
    'REPOSICION' AS tipo_alerta
FROM v_alertas_reorden
UNION ALL
SELECT
    a.nombre AS almacen,
    p.sku,
    p.nombre AS producto,
    0 AS punto_reorden,
    0 AS stock_minimo,
    i.cantidad_existente AS stock_actual,
    DATEDIFF(l.fecha_vencimiento, CURDATE()) AS cantidad_alerta,
    'LOTE_POR_VENCER' AS tipo_alerta
FROM lote AS l
JOIN producto AS p ON p.id_producto = l.id_producto
JOIN inventario AS i ON i.id_lote = l.id_lote
JOIN ubicacion AS u ON u.id_ubicacion = i.id_ubicacion
JOIN almacen AS a ON a.id_almacen = u.id_almacen
WHERE l.fecha_vencimiento IS NOT NULL
  AND i.cantidad_existente > 0
  AND l.fecha_vencimiento BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 30 DAY)
ORDER BY almacen, tipo_alerta, cantidad_alerta ASC;

-- @tab: Bitácora histórica de cambios
SELECT
    lh.id_log,
    lh.fecha_hora,
    lh.accion,
    lh.tabla_afectada,
    lh.id_registro_afectado,
    COALESCE(CONCAT(e.nombre, ' ', e.apellido), 'SISTEMA / TRIGGER') AS responsable,
    lh.detalle_cambio
FROM log_historico AS lh
LEFT JOIN empleado AS e ON e.id_empleado = lh.id_empleado
ORDER BY lh.fecha_hora DESC, lh.id_log DESC;
