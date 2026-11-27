-- Ejecutar almacen.sql y luego wms_extension.sql antes de usar estas consultas.
-- Los marcadores -- @tab: organizan las pestañas de la interfaz web.

-- @tab: Resumen del sistema
SELECT 'Almacenes' AS entidad, COUNT(*) AS registros FROM almacen
UNION ALL SELECT 'Sectores', COUNT(*) FROM sector
UNION ALL SELECT 'Empleados', COUNT(*) FROM empleado
UNION ALL SELECT 'Ubicaciones', COUNT(*) FROM ubicacion
UNION ALL SELECT 'Productos', COUNT(*) FROM producto
UNION ALL SELECT 'Lotes', COUNT(*) FROM lote
UNION ALL SELECT 'Inventario por ubicación', COUNT(*) FROM inventario
UNION ALL SELECT 'Movimientos', COUNT(*) FROM movimiento
UNION ALL SELECT 'Documentos contables', COUNT(*) FROM documento_contable
UNION ALL SELECT 'Pagos', COUNT(*) FROM pago
UNION ALL SELECT 'Guías de despacho', COUNT(*) FROM guia_despacho
UNION ALL SELECT 'Auditorías', COUNT(*) FROM auditoria_inventario
ORDER BY entidad;

-- @tab: Catálogo y relaciones
SELECT
    p.id_producto,
    p.nombre AS producto,
    p.descripcion,
    c.nombre AS categoria,
    pr.nombre AS proveedor,
    pr.telefono AS telefono_proveedor,
    p.precio_unitario,
    p.stock_minimo
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
JOIN proveedor AS pr ON pr.id_proveedor = p.id_proveedor
ORDER BY c.nombre, p.nombre;

-- @tab: Personal por sector y almacén
SELECT
    s.nombre AS sector,
    CONCAT(e.nombre, ' ', e.apellido) AS empleado,
    e.cargo,
    e.telefono,
    a.nombre AS almacen,
    a.direccion
FROM empleado AS e
JOIN sector AS s ON s.id_sector = e.id_sector
JOIN almacen AS a ON a.id_almacen = e.id_almacen
ORDER BY s.nombre, a.nombre, e.apellido, e.nombre;

-- @tab: Ubicaciones físicas
SELECT
    a.nombre AS almacen,
    u.id_ubicacion,
    u.pasillo,
    u.estanteria,
    u.nivel,
    u.bin,
    u.codigo_barras
FROM ubicacion AS u
JOIN almacen AS a ON a.id_almacen = u.id_almacen
ORDER BY a.nombre, u.pasillo, u.estanteria, u.nivel, u.bin;

-- @tab: Inventario por ubicación
SELECT
    a.nombre AS almacen,
    u.pasillo,
    u.estanteria,
    u.nivel,
    u.bin,
    p.nombre AS producto,
    l.numero_lote,
    l.fecha_vencimiento,
    es.nombre AS estado_stock,
    es.permite_venta,
    i.cantidad_existente
FROM inventario AS i
JOIN almacen AS a ON a.id_almacen = i.id_almacen
JOIN ubicacion AS u
  ON u.id_ubicacion = i.id_ubicacion
 AND u.id_almacen = i.id_almacen
JOIN producto AS p ON p.id_producto = i.id_producto
LEFT JOIN lote AS l
  ON l.id_lote = i.id_lote
 AND l.id_producto = i.id_producto
JOIN estado_stock AS es ON es.id_estado = i.id_estado
ORDER BY a.nombre, u.pasillo, u.estanteria, p.nombre;

-- @tab: Lotes y vencimientos
SELECT
    p.nombre AS producto,
    l.numero_lote,
    l.fecha_fabricacion,
    l.fecha_vencimiento,
    l.estado_calidad,
    COALESCE(SUM(i.cantidad_existente), 0) AS unidades_en_inventario
FROM lote AS l
JOIN producto AS p ON p.id_producto = l.id_producto
LEFT JOIN inventario AS i
  ON i.id_lote = l.id_lote
 AND i.id_producto = l.id_producto
GROUP BY
    p.id_producto, p.nombre, l.id_lote, l.numero_lote,
    l.fecha_fabricacion, l.fecha_vencimiento, l.estado_calidad
ORDER BY l.fecha_vencimiento, p.nombre;

-- @tab: Alerta de stock crítico
SELECT
    a.nombre AS almacen,
    p.id_producto,
    p.nombre AS producto,
    r.stock_minimo,
    r.punto_reorden,
    r.stock_maximo,
    COALESCE(SUM(CASE WHEN es.permite_venta THEN i.cantidad_existente ELSE 0 END), 0)
        AS stock_actual,
    GREATEST(
        r.punto_reorden
        - COALESCE(SUM(CASE WHEN es.permite_venta THEN i.cantidad_existente ELSE 0 END), 0),
        0
    ) AS cantidad_a_reponer
FROM regla_reorden AS r
JOIN almacen AS a ON a.id_almacen = r.id_almacen
JOIN producto AS p ON p.id_producto = r.id_producto
LEFT JOIN inventario AS i
  ON i.id_almacen = r.id_almacen
 AND i.id_producto = r.id_producto
LEFT JOIN estado_stock AS es ON es.id_estado = i.id_estado
GROUP BY
    a.id_almacen, a.nombre, p.id_producto, p.nombre,
    r.stock_minimo, r.punto_reorden, r.stock_maximo
HAVING stock_actual <= r.punto_reorden
ORDER BY a.nombre, p.nombre;

-- @tab: Picking FEFO
SELECT
    p.nombre AS producto,
    l.numero_lote,
    l.fecha_vencimiento,
    DATEDIFF(l.fecha_vencimiento, CURRENT_DATE) AS dias_para_vencer,
    u.pasillo,
    u.estanteria,
    u.nivel,
    u.bin AS ubicacion_fisica,
    i.cantidad_existente,
    es.nombre AS estado_stock
FROM inventario AS i
JOIN producto AS p ON p.id_producto = i.id_producto
JOIN lote AS l
  ON l.id_lote = i.id_lote
 AND l.id_producto = i.id_producto
JOIN ubicacion AS u
  ON u.id_ubicacion = i.id_ubicacion
 AND u.id_almacen = i.id_almacen
JOIN estado_stock AS es ON es.id_estado = i.id_estado
WHERE es.permite_venta = TRUE
  AND i.cantidad_existente > 0
  AND l.fecha_vencimiento IS NOT NULL
  AND l.fecha_vencimiento >= CURRENT_DATE
ORDER BY l.fecha_vencimiento, p.nombre, u.pasillo, u.estanteria, u.nivel, u.bin;

-- @tab: Movimientos y detalle
SELECT
    m.id_movimiento,
    m.fecha,
    m.tipo_movimiento,
    a.nombre AS almacen,
    CONCAT(e.nombre, ' ', e.apellido) AS empleado_responsable,
    p.nombre AS producto,
    d.cantidad,
    d.valor_unitario,
    d.impuesto_pct,
    ROUND(d.cantidad * d.valor_unitario * (1 + d.impuesto_pct / 100), 2) AS total_linea
FROM movimiento AS m
JOIN almacen AS a ON a.id_almacen = m.id_almacen
JOIN empleado AS e
  ON e.id_empleado = m.id_empleado
 AND e.id_almacen = m.id_almacen
JOIN detalle_movimiento AS d ON d.id_movimiento = m.id_movimiento
JOIN producto AS p ON p.id_producto = d.id_producto
ORDER BY m.fecha DESC, m.id_movimiento DESC, d.id_detalle;

-- @tab: Documentos y pagos
SELECT
    dc.tipo_documento,
    dc.numero_documento,
    dc.fecha_emision,
    dc.fecha_vencimiento,
    dc.estado,
    pr.nombre AS proveedor,
    cl.nombre AS cliente,
    m.id_movimiento,
    CONCAT(e.nombre, ' ', e.apellido) AS registrado_por,
    COALESCE(SUM(pg.monto), 0) AS total_pagado
FROM documento_contable AS dc
LEFT JOIN proveedor AS pr ON pr.id_proveedor = dc.id_proveedor
LEFT JOIN cliente AS cl ON cl.id_cliente = dc.id_cliente
LEFT JOIN movimiento AS m ON m.id_movimiento = dc.id_movimiento
JOIN empleado AS e ON e.id_empleado = dc.id_empleado_registro
LEFT JOIN pago AS pg ON pg.id_documento = dc.id_documento
GROUP BY
    dc.id_documento, dc.tipo_documento, dc.numero_documento,
    dc.fecha_emision, dc.fecha_vencimiento, dc.estado,
    pr.nombre, cl.nombre, m.id_movimiento, e.nombre, e.apellido
ORDER BY dc.fecha_emision DESC, dc.id_documento DESC;

-- @tab: Despachos y bitácora
SELECT
    g.id_guia,
    dc.numero_documento,
    g.transportista,
    g.numero_guia_seguimiento,
    g.estado_envio,
    g.bultos,
    g.peso_kg,
    g.fecha_despacho,
    CONCAT(e.nombre, ' ', e.apellido) AS preparado_por
FROM guia_despacho AS g
JOIN documento_contable AS dc ON dc.id_documento = g.id_documento
JOIN empleado AS e ON e.id_empleado = g.id_empleado_preparador
ORDER BY g.fecha_despacho DESC, g.id_guia DESC;

SELECT
    l.fecha_hora,
    CONCAT(e.nombre, ' ', e.apellido) AS empleado,
    l.accion,
    l.tabla_afectada,
    l.id_registro_afectado,
    l.detalle_cambio
FROM log_historico AS l
JOIN empleado AS e ON e.id_empleado = l.id_empleado
ORDER BY l.fecha_hora DESC, l.id_log DESC;

-- @tab: Auditorías de inventario
SELECT
    ai.id_auditoria,
    ai.fecha_auditoria,
    ai.tipo,
    ai.estado,
    CONCAT(e.nombre, ' ', e.apellido) AS auditor,
    u.codigo_barras,
    p.nombre AS producto,
    aid.cantidad_sistema,
    aid.cantidad_fisica,
    aid.diferencia
FROM auditoria_inventario AS ai
JOIN empleado AS e ON e.id_empleado = ai.id_empleado_auditor
LEFT JOIN auditoria_inventario_detalle AS aid
    ON aid.id_auditoria = ai.id_auditoria
LEFT JOIN ubicacion AS u ON u.id_ubicacion = aid.id_ubicacion
LEFT JOIN producto AS p ON p.id_producto = aid.id_producto
ORDER BY ai.fecha_auditoria DESC, ai.id_auditoria, aid.id_detalle_auditoria;

-- @tab: Comprobación de relaciones
SELECT 'empleados sin sector' AS verificacion, COUNT(*) AS inconsistencias
FROM empleado AS e LEFT JOIN sector AS s ON s.id_sector = e.id_sector
WHERE s.id_sector IS NULL
UNION ALL
SELECT 'ubicaciones sin almacén', COUNT(*)
FROM ubicacion AS u LEFT JOIN almacen AS a ON a.id_almacen = u.id_almacen
WHERE a.id_almacen IS NULL
UNION ALL
SELECT 'productos sin categoría', COUNT(*)
FROM producto AS p LEFT JOIN categoria AS c ON c.id_categoria = p.id_categoria
WHERE c.id_categoria IS NULL
UNION ALL
SELECT 'productos sin proveedor', COUNT(*)
FROM producto AS p LEFT JOIN proveedor AS pr ON pr.id_proveedor = p.id_proveedor
WHERE pr.id_proveedor IS NULL
UNION ALL
SELECT 'inventario con ubicación de otro almacén', COUNT(*)
FROM inventario AS i
LEFT JOIN ubicacion AS u
  ON u.id_ubicacion = i.id_ubicacion
 AND u.id_almacen = i.id_almacen
WHERE u.id_ubicacion IS NULL
UNION ALL
SELECT 'inventario con lote de otro producto', COUNT(*)
FROM inventario AS i
JOIN lote AS l ON l.id_lote = i.id_lote
WHERE l.id_producto <> i.id_producto;

-- @tab: Diccionario de tablas y tipos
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
ORDER BY c.table_name, c.ordinal_position;

-- @tab: Claves foráneas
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

-- @tab: Consulta general de productos
SELECT
    p.id_producto,
    p.nombre,
    p.precio_unitario,
    p.stock_minimo,
    c.nombre AS categoria,
    pr.nombre AS proveedor,
    p.activo
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
JOIN proveedor AS pr ON pr.id_proveedor = p.id_proveedor
ORDER BY p.id_producto;

-- @tab: Producto por clave primaria
SELECT
    p.id_producto,
    p.nombre,
    p.descripcion,
    p.precio_unitario,
    p.stock_minimo,
    c.nombre AS categoria,
    pr.nombre AS proveedor,
    p.activo
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
JOIN proveedor AS pr ON pr.id_proveedor = p.id_proveedor
WHERE p.id_producto = 1;

-- @tab: Busqueda por múltiples criterios
SELECT
    p.id_producto,
    p.nombre,
    p.precio_unitario,
    c.nombre AS categoria,
    pr.nombre AS proveedor
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
JOIN proveedor AS pr ON pr.id_proveedor = p.id_proveedor
WHERE p.activo = TRUE
  AND p.precio_unitario BETWEEN 1.00 AND 5.00
  AND c.id_categoria = 1
  AND p.nombre LIKE '%Agua%'
ORDER BY p.precio_unitario ASC, p.nombre ASC;

-- @tab: Registros activos
SELECT
    p.id_producto,
    p.nombre,
    p.precio_unitario,
    c.nombre AS categoria
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
WHERE p.activo = TRUE
ORDER BY p.nombre;

-- @tab: Registros inactivos
SELECT
    p.id_producto,
    p.nombre,
    p.precio_unitario,
    c.nombre AS categoria
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
WHERE p.activo = FALSE
ORDER BY p.nombre;

-- @tab: Tres tablas relacionadas
SELECT
    m.id_movimiento,
    m.fecha,
    m.tipo_movimiento,
    a.nombre AS almacen,
    CONCAT(e.nombre, ' ', e.apellido) AS empleado,
    p.nombre AS producto,
    d.cantidad
FROM movimiento AS m
JOIN almacen AS a ON a.id_almacen = m.id_almacen
JOIN empleado AS e
  ON e.id_empleado = m.id_empleado
 AND e.id_almacen = m.id_almacen
JOIN detalle_movimiento AS d ON d.id_movimiento = m.id_movimiento
JOIN producto AS p ON p.id_producto = d.id_producto
ORDER BY m.fecha DESC;

-- @tab: Funciones agregadas
SELECT
    c.nombre AS categoria,
    COUNT(p.id_producto) AS total_productos,
    ROUND(AVG(p.precio_unitario), 2) AS precio_promedio,
    SUM(i.cantidad_existente) AS unidades_disponibles,
    MAX(p.precio_unitario) AS precio_mayor
FROM categoria AS c
JOIN producto AS p ON p.id_categoria = c.id_categoria
LEFT JOIN inventario AS i ON i.id_producto = p.id_producto
GROUP BY c.id_categoria, c.nombre
ORDER BY unidades_disponibles DESC, c.nombre;

-- @tab: Funciones de fecha
SELECT
    m.id_movimiento,
    m.fecha,
    YEAR(m.fecha) AS anio,
    MONTH(m.fecha) AS mes,
    DATE_FORMAT(m.fecha, '%Y-%m') AS periodo,
    DATEDIFF(CURRENT_DATE, m.fecha) AS dias_desde_movimiento,
    m.tipo_movimiento
FROM movimiento AS m
WHERE m.fecha >= DATE_SUB(CURRENT_DATE, INTERVAL 365 DAY)
ORDER BY m.fecha DESC;

-- @tab: Subconsulta de relevancia
SELECT
    p.id_producto,
    p.nombre,
    p.precio_unitario,
    (SELECT SUM(d.cantidad)
     FROM detalle_movimiento AS d
     WHERE d.id_producto = p.id_producto) AS unidades_movidas
FROM producto AS p
WHERE p.id_producto IN (
    SELECT d.id_producto
    FROM detalle_movimiento AS d
    GROUP BY d.id_producto
    HAVING SUM(d.cantidad) >= 10
)
ORDER BY unidades_movidas DESC, p.nombre;

-- @tab: Filtros y ordenamiento avanzado
SELECT
    p.id_producto,
    p.nombre,
    p.precio_unitario,
    p.stock_minimo,
    pr.nombre AS proveedor,
    CASE
        WHEN p.precio_unitario >= 5 THEN 'ALTO'
        WHEN p.precio_unitario >= 2 THEN 'MEDIO'
        ELSE 'BAJO'
    END AS segmento_precio
FROM producto AS p
JOIN proveedor AS pr ON pr.id_proveedor = p.id_proveedor
WHERE p.activo = TRUE
  AND p.precio_unitario > 0
  AND pr.nit IS NOT NULL
ORDER BY
    CASE segmento_precio
        WHEN 'ALTO' THEN 1
        WHEN 'MEDIO' THEN 2
        ELSE 3
    END,
    p.precio_unitario DESC,
    p.nombre ASC;

-- @tab: Reporte general del sistema
SELECT
    'PRODUCTOS' AS entidad,
    COUNT(*) AS registros,
    SUM(CASE WHEN activo = TRUE THEN 1 ELSE 0 END) AS activos,
    SUM(CASE WHEN activo = FALSE THEN 1 ELSE 0 END) AS inactivos
FROM producto
UNION ALL
SELECT 'DOCUMENTOS', COUNT(*),
       SUM(CASE WHEN estado NOT IN ('ANULADO', 'CERRADO') THEN 1 ELSE 0 END),
       SUM(CASE WHEN estado IN ('ANULADO', 'CERRADO') THEN 1 ELSE 0 END)
FROM documento_contable
UNION ALL
SELECT 'MOVIMIENTOS', COUNT(*),
       SUM(CASE WHEN tipo_movimiento = 'ENTRADA' THEN 1 ELSE 0 END),
       SUM(CASE WHEN tipo_movimiento = 'SALIDA' THEN 1 ELSE 0 END)
FROM movimiento;

-- @tab: Reporte por fechas
SELECT
    m.id_movimiento,
    m.fecha,
    m.tipo_movimiento,
    a.nombre AS almacen,
    CONCAT(e.nombre, ' ', e.apellido) AS responsable,
    COUNT(d.id_producto) AS tipos_de_producto,
    SUM(d.cantidad) AS cantidad_total
FROM movimiento AS m
JOIN almacen AS a ON a.id_almacen = m.id_almacen
JOIN empleado AS e
  ON e.id_empleado = m.id_empleado
 AND e.id_almacen = m.id_almacen
LEFT JOIN detalle_movimiento AS d ON d.id_movimiento = m.id_movimiento
WHERE m.fecha BETWEEN DATE_SUB(CURRENT_DATE, INTERVAL 365 DAY) AND CURRENT_DATE
GROUP BY
    m.id_movimiento, m.fecha, m.tipo_movimiento,
    a.nombre, e.nombre, e.apellido
ORDER BY m.fecha DESC, m.id_movimiento DESC;

-- @tab: Reporte resumido por almacén
SELECT
    a.id_almacen,
    a.nombre AS almacen,
    COUNT(DISTINCT i.id_producto) AS productos_distintos,
    SUM(i.cantidad_existente) AS stock_total,
    SUM(CASE WHEN es.permite_venta THEN i.cantidad_existente ELSE 0 END) AS stock_vendible,
    SUM(CASE WHEN es.permite_venta = FALSE THEN i.cantidad_existente ELSE 0 END) AS stock_retenido
FROM almacen AS a
LEFT JOIN inventario AS i ON i.id_almacen = a.id_almacen
LEFT JOIN estado_stock AS es ON es.id_estado = i.id_estado
GROUP BY a.id_almacen, a.nombre
ORDER BY stock_total DESC;

-- @tab: Reporte detallado por entidad
SELECT
    p.id_producto,
    p.nombre AS producto,
    c.nombre AS categoria,
    pr.nombre AS proveedor,
    a.nombre AS almacen,
    u.codigo_barras,
    l.numero_lote,
    es.nombre AS estado_stock,
    i.cantidad_existente
FROM producto AS p
JOIN categoria AS c ON c.id_categoria = p.id_categoria
JOIN proveedor AS pr ON pr.id_proveedor = p.id_proveedor
JOIN inventario AS i ON i.id_producto = p.id_producto
JOIN almacen AS a ON a.id_almacen = i.id_almacen
JOIN ubicacion AS u ON u.id_ubicacion = i.id_ubicacion
LEFT JOIN lote AS l
  ON l.id_lote = i.id_lote
 AND l.id_producto = p.id_producto
JOIN estado_stock AS es ON es.id_estado = i.id_estado
ORDER BY p.nombre, a.nombre, u.codigo_barras;

-- @tab: Reporte histórico
SELECT
    l.fecha_hora,
    l.accion,
    l.tabla_afectada,
    l.id_registro_afectado,
    CONCAT(e.nombre, ' ', e.apellido) AS usuario,
    l.detalle_cambio
FROM log_historico AS l
JOIN empleado AS e ON e.id_empleado = l.id_empleado
ORDER BY l.fecha_hora DESC, l.id_log DESC;

-- @tab: Diez registros con mayor movimiento
SELECT
    p.id_producto,
    p.nombre AS producto,
    COUNT(d.id_movimiento) AS numero_movimientos,
    SUM(d.cantidad) AS unidades_movidas
FROM producto AS p
JOIN detalle_movimiento AS d ON d.id_producto = p.id_producto
GROUP BY p.id_producto, p.nombre
ORDER BY numero_movimientos DESC, unidades_movidas DESC
LIMIT 10;

-- @tab: Reporte de alertas WMS
SELECT
    a.nombre AS almacen,
    p.id_producto,
    p.nombre AS producto,
    r.punto_reorden,
    r.stock_minimo,
    SUM(CASE WHEN es.permite_venta THEN i.cantidad_existente ELSE 0 END) AS stock_actual,
    GREATEST(
        r.punto_reorden - SUM(CASE WHEN es.permite_venta THEN i.cantidad_existente ELSE 0 END),
        0
    ) AS cantidad_alerta,
    'REPOSICION' AS tipo_alerta
FROM regla_reorden AS r
JOIN almacen AS a ON a.id_almacen = r.id_almacen
JOIN producto AS p ON p.id_producto = r.id_producto
LEFT JOIN inventario AS i
  ON i.id_almacen = r.id_almacen
 AND i.id_producto = p.id_producto
LEFT JOIN estado_stock AS es ON es.id_estado = i.id_estado
GROUP BY
    a.id_almacen, a.nombre, p.id_producto, p.nombre,
    r.punto_reorden, r.stock_minimo
HAVING stock_actual <= r.punto_reorden
UNION ALL
SELECT
    a.nombre,
    p.id_producto,
    p.nombre,
    0,
    0,
    i.cantidad_existente,
    1,
    'LOTE_POR_VENCER'
FROM lote AS l
JOIN producto AS p ON p.id_producto = l.id_producto
JOIN inventario AS i ON i.id_lote = l.id_lote
JOIN almacen AS a ON a.id_almacen = i.id_almacen
WHERE l.fecha_vencimiento IS NOT NULL
  AND l.fecha_vencimiento BETWEEN CURRENT_DATE AND DATE_ADD(CURRENT_DATE, INTERVAL 30 DAY)
ORDER BY almacen, tipo_alerta, cantidad_alerta DESC;
