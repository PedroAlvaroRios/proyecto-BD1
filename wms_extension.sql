-- Ejecutar después de almacen.sql sobre la base mini_mundo_almacen.
-- Esta migración conserva el inventario anterior como inventario_resumen.
-- Hacer una copia de seguridad antes de ejecutarla; es una migración de una sola vez.
USE mini_mundo_almacen;

CREATE TABLE sector (
    id_sector INT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(80) NOT NULL,
    descripcion VARCHAR(255),
    PRIMARY KEY (id_sector),
    UNIQUE KEY uq_sector_nombre (nombre)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

INSERT INTO sector (id_sector, nombre, descripcion)
VALUES (1, 'Operaciones', 'Sector operativo del almacén');

ALTER TABLE empleado
    ADD COLUMN id_sector INT UNSIGNED NULL AFTER cargo;

UPDATE empleado
SET id_sector = 1
WHERE id_sector IS NULL;

ALTER TABLE empleado
    MODIFY COLUMN id_sector INT UNSIGNED NOT NULL,
    ADD KEY idx_empleado_sector (id_sector),
    ADD CONSTRAINT fk_empleado_sector
        FOREIGN KEY (id_sector) REFERENCES sector (id_sector)
        ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE producto
    ADD COLUMN descripcion VARCHAR(255) NULL AFTER nombre,
    ADD COLUMN activo BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE proveedor
    ADD COLUMN activo BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE empleado
    ADD COLUMN activo BOOLEAN NOT NULL DEFAULT TRUE;

CREATE TABLE cliente (
    id_cliente INT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(100) NOT NULL,
    nit VARCHAR(20) NOT NULL,
    telefono VARCHAR(25),
    correo VARCHAR(120),
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (id_cliente),
    UNIQUE KEY uq_cliente_nit (nit)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE ubicacion (
    id_ubicacion BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_almacen INT UNSIGNED NOT NULL,
    pasillo VARCHAR(20) NOT NULL,
    estanteria VARCHAR(20) NOT NULL,
    nivel VARCHAR(20) NOT NULL,
    bin VARCHAR(20) NOT NULL,
    codigo_barras VARCHAR(100) NOT NULL,
    PRIMARY KEY (id_ubicacion),
    UNIQUE KEY uq_ubicacion_codigo_barras (codigo_barras),
    UNIQUE KEY uq_ubicacion_almacen_codigo (id_ubicacion, id_almacen),
    UNIQUE KEY uq_ubicacion_posicion
        (id_almacen, pasillo, estanteria, nivel, bin),
    CONSTRAINT fk_ubicacion_almacen
        FOREIGN KEY (id_almacen) REFERENCES almacen (id_almacen)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE lote (
    id_lote BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_producto INT UNSIGNED NOT NULL,
    numero_lote VARCHAR(80) NOT NULL,
    fecha_fabricacion DATE,
    fecha_vencimiento DATE,
    estado_calidad VARCHAR(40) NOT NULL DEFAULT 'PENDIENTE',
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (id_lote),
    UNIQUE KEY uq_lote_producto_numero (id_producto, numero_lote),
    UNIQUE KEY uq_lote_id_producto (id_lote, id_producto),
    CONSTRAINT chk_lote_fechas CHECK (
        fecha_fabricacion IS NULL OR fecha_vencimiento IS NULL
        OR fecha_vencimiento >= fecha_fabricacion
    ),
    CONSTRAINT fk_lote_producto
        FOREIGN KEY (id_producto) REFERENCES producto (id_producto)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE estado_stock (
    id_estado INT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(40) NOT NULL,
    permite_venta BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (id_estado),
    UNIQUE KEY uq_estado_stock_nombre (nombre)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

INSERT INTO estado_stock (id_estado, nombre, permite_venta)
VALUES
    (1, 'DISPONIBLE', TRUE),
    (2, 'DANADO', FALSE),
    (3, 'RESERVADO', FALSE),
    (4, 'CUARENTENA', FALSE);

CREATE TABLE regla_reorden (
    id_regla BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_producto INT UNSIGNED NOT NULL,
    id_almacen INT UNSIGNED NOT NULL,
    stock_minimo INT UNSIGNED NOT NULL DEFAULT 0,
    stock_maximo INT UNSIGNED NOT NULL,
    punto_reorden INT UNSIGNED NOT NULL,
    PRIMARY KEY (id_regla),
    UNIQUE KEY uq_regla_producto_almacen (id_producto, id_almacen),
    CONSTRAINT chk_regla_reorden_niveles CHECK (
        stock_maximo >= stock_minimo AND punto_reorden >= stock_minimo
    ),
    CONSTRAINT fk_regla_reorden_producto
        FOREIGN KEY (id_producto) REFERENCES producto (id_producto)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_regla_reorden_almacen
        FOREIGN KEY (id_almacen) REFERENCES almacen (id_almacen)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE auditoria_inventario (
    id_auditoria BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    fecha_auditoria DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    tipo VARCHAR(40) NOT NULL,
    estado VARCHAR(30) NOT NULL DEFAULT 'ABIERTA',
    id_empleado_auditor INT UNSIGNED NOT NULL,
    PRIMARY KEY (id_auditoria),
    KEY idx_auditoria_fecha (fecha_auditoria),
    CONSTRAINT fk_auditoria_empleado
        FOREIGN KEY (id_empleado_auditor) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE auditoria_inventario_detalle (
    id_detalle_auditoria BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_auditoria BIGINT UNSIGNED NOT NULL,
    id_ubicacion BIGINT UNSIGNED NOT NULL,
    id_producto INT UNSIGNED NOT NULL,
    cantidad_sistema INT UNSIGNED NOT NULL,
    cantidad_fisica INT UNSIGNED NOT NULL,
    diferencia BIGINT NOT NULL,
    PRIMARY KEY (id_detalle_auditoria),
    KEY idx_auditoria_detalle_auditoria (id_auditoria),
    CONSTRAINT fk_auditoria_detalle_cabecera
        FOREIGN KEY (id_auditoria) REFERENCES auditoria_inventario (id_auditoria)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_auditoria_detalle_ubicacion
        FOREIGN KEY (id_ubicacion) REFERENCES ubicacion (id_ubicacion)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_auditoria_detalle_producto
        FOREIGN KEY (id_producto) REFERENCES producto (id_producto)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE documento_contable (
    id_documento BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    tipo_documento VARCHAR(30) NOT NULL,
    numero_documento VARCHAR(50) NOT NULL,
    fecha_emision DATE NOT NULL,
    fecha_vencimiento DATE,
    estado VARCHAR(30) NOT NULL DEFAULT 'EMITIDO',
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    id_proveedor INT UNSIGNED,
    id_cliente INT UNSIGNED,
    id_movimiento INT UNSIGNED,
    id_empleado_registro INT UNSIGNED NOT NULL,
    PRIMARY KEY (id_documento),
    UNIQUE KEY uq_documento_numero (tipo_documento, numero_documento),
    KEY idx_documento_fecha (fecha_emision),
    CONSTRAINT chk_documento_fechas CHECK (
        fecha_vencimiento IS NULL OR fecha_vencimiento >= fecha_emision
    ),
    CONSTRAINT fk_documento_proveedor
        FOREIGN KEY (id_proveedor) REFERENCES proveedor (id_proveedor)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_documento_cliente
        FOREIGN KEY (id_cliente) REFERENCES cliente (id_cliente)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_documento_movimiento
        FOREIGN KEY (id_movimiento) REFERENCES movimiento (id_movimiento)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_documento_empleado
        FOREIGN KEY (id_empleado_registro) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE pago (
    id_pago BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_documento BIGINT UNSIGNED NOT NULL,
    fecha_pago DATE NOT NULL,
    monto DECIMAL(12,2) NOT NULL,
    metodo_pago VARCHAR(30) NOT NULL,
    referencia VARCHAR(100),
    id_empleado_registro INT UNSIGNED NOT NULL,
    PRIMARY KEY (id_pago),
    KEY idx_pago_documento (id_documento),
    UNIQUE KEY uq_pago_referencia (referencia),
    CONSTRAINT chk_pago_monto CHECK (monto > 0),
    CONSTRAINT fk_pago_documento
        FOREIGN KEY (id_documento) REFERENCES documento_contable (id_documento)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_pago_empleado
        FOREIGN KEY (id_empleado_registro) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE guia_despacho (
    id_guia BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_documento BIGINT UNSIGNED NOT NULL,
    transportista VARCHAR(100) NOT NULL,
    numero_guia_seguimiento VARCHAR(100),
    estado_envio VARCHAR(30) NOT NULL DEFAULT 'PREPARANDO',
    bultos INT UNSIGNED NOT NULL DEFAULT 1,
    peso_kg DECIMAL(10,3) NOT NULL DEFAULT 0,
    fecha_despacho DATETIME,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    id_empleado_preparador INT UNSIGNED NOT NULL,
    PRIMARY KEY (id_guia),
    UNIQUE KEY uq_guia_documento (id_documento),
    UNIQUE KEY uq_guia_seguimiento (numero_guia_seguimiento),
    CONSTRAINT chk_guia_bultos CHECK (bultos > 0),
    CONSTRAINT chk_guia_peso CHECK (peso_kg >= 0),
    CONSTRAINT fk_guia_documento
        FOREIGN KEY (id_documento) REFERENCES documento_contable (id_documento)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_guia_empleado
        FOREIGN KEY (id_empleado_preparador) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE log_historico (
    id_log BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    fecha_hora DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    id_empleado INT UNSIGNED NOT NULL,
    accion VARCHAR(80) NOT NULL,
    tabla_afectada VARCHAR(64) NOT NULL,
    id_registro_afectado VARCHAR(100) NOT NULL,
    detalle_cambio TEXT,
    PRIMARY KEY (id_log),
    KEY idx_log_fecha (fecha_hora),
    KEY idx_log_registro (tabla_afectada, id_registro_afectado),
    CONSTRAINT fk_log_empleado
        FOREIGN KEY (id_empleado) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

ALTER TABLE movimiento
    DROP CHECK chk_movimiento_tipo,
    CHANGE COLUMN tipo tipo_movimiento VARCHAR(10) NOT NULL,
    ADD CONSTRAINT chk_movimiento_tipo
        CHECK (tipo_movimiento IN ('ENTRADA', 'SALIDA'));

ALTER TABLE detalle_movimiento
    ADD COLUMN id_detalle BIGINT UNSIGNED NOT NULL AUTO_INCREMENT UNIQUE FIRST,
    ADD COLUMN valor_unitario DECIMAL(12,2),
    ADD COLUMN impuesto_pct DECIMAL(5,2),
    ADD CONSTRAINT chk_detalle_valor
        CHECK (valor_unitario IS NULL OR valor_unitario >= 0),
    ADD CONSTRAINT chk_detalle_impuesto
        CHECK (impuesto_pct IS NULL OR (impuesto_pct >= 0 AND impuesto_pct <= 100));

RENAME TABLE inventario TO inventario_resumen;

CREATE TABLE inventario (
    id_inventario BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_almacen INT UNSIGNED NOT NULL,
    id_ubicacion BIGINT UNSIGNED NOT NULL,
    id_producto INT UNSIGNED NOT NULL,
    id_lote BIGINT UNSIGNED,
    id_estado INT UNSIGNED NOT NULL DEFAULT 1,
    cantidad_existente INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (id_inventario),
    UNIQUE KEY uq_inventario_ubicacion_producto_lote
        (id_ubicacion, id_producto, id_lote, id_estado),
    KEY idx_inventario_almacen_producto (id_almacen, id_producto),
    KEY idx_inventario_lote_producto (id_lote, id_producto),
    CONSTRAINT fk_inventario_wms_almacen
        FOREIGN KEY (id_almacen) REFERENCES almacen (id_almacen)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_inventario_wms_ubicacion_almacen
        FOREIGN KEY (id_ubicacion, id_almacen)
        REFERENCES ubicacion (id_ubicacion, id_almacen)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_inventario_wms_lote_producto
        FOREIGN KEY (id_lote, id_producto)
        REFERENCES lote (id_lote, id_producto)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_inventario_wms_producto
        FOREIGN KEY (id_producto) REFERENCES producto (id_producto)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_inventario_wms_estado
        FOREIGN KEY (id_estado) REFERENCES estado_stock (id_estado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- Crear ubicaciones marcadas como "sin asignar" para migrar el stock existente.
INSERT INTO ubicacion
    (id_almacen, pasillo, estanteria, nivel, bin, codigo_barras)
SELECT a.id_almacen, 'SIN-ASIGNAR', 'NA', 'NA', 'NA',
       CONCAT('LEGACY-ALMACEN-', a.id_almacen)
FROM almacen AS a;

INSERT INTO inventario
    (id_almacen, id_ubicacion, id_producto, id_lote, id_estado, cantidad_existente)
SELECT ir.id_almacen, u.id_ubicacion, ir.id_producto, NULL, 1, ir.cantidad
FROM inventario_resumen AS ir
JOIN ubicacion AS u
  ON u.id_almacen = ir.id_almacen
 AND u.codigo_barras = CONCAT('LEGACY-ALMACEN-', ir.id_almacen);

INSERT INTO inventario
    (id_almacen, id_ubicacion, id_producto, id_lote, id_estado, cantidad_existente)
SELECT a.id_almacen, u.id_ubicacion, p.id_producto, NULL, 1, 0
FROM almacen AS a
CROSS JOIN producto AS p
JOIN ubicacion AS u
  ON u.id_almacen = a.id_almacen
 AND u.codigo_barras = CONCAT('LEGACY-ALMACEN-', a.id_almacen)
WHERE NOT EXISTS (
    SELECT 1
    FROM inventario AS i
    WHERE i.id_almacen = a.id_almacen
      AND i.id_ubicacion = u.id_ubicacion
      AND i.id_producto = p.id_producto
);

INSERT INTO regla_reorden
    (id_producto, id_almacen, stock_minimo, stock_maximo, punto_reorden)
SELECT p.id_producto, a.id_almacen, p.stock_minimo,
       p.stock_minimo + 100, p.stock_minimo
FROM producto AS p
CROSS JOIN almacen AS a;
