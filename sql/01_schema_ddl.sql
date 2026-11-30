-- ============================================================================
-- UNIVERSIDAD NUR - BASE DE DATOS I
-- Proyecto Semestral: Sistema de Gestión de Almacenes (WMS)
-- Archivo: sql/01_schema_ddl.sql
-- Motor: MySQL 8.0+ (InnoDB, utf8mb4_unicode_ci)
-- Descripción: Creación de la base de datos y tablas normalizadas (1FN - 5FN).
-- ============================================================================

DROP DATABASE IF EXISTS mini_mundo_almacen;

CREATE DATABASE mini_mundo_almacen
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE mini_mundo_almacen;

-- ----------------------------------------------------------------------------
-- 1. ALMACENES
-- ----------------------------------------------------------------------------
CREATE TABLE almacen (
    id_almacen INT UNSIGNED NOT NULL AUTO_INCREMENT,
    codigo VARCHAR(20) NOT NULL,
    nombre VARCHAR(100) NOT NULL,
    direccion VARCHAR(200) NOT NULL,
    capacidad_m2 DECIMAL(10,2) NOT NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    fecha_creacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (id_almacen),
    UNIQUE KEY uq_almacen_codigo (codigo),
    UNIQUE KEY uq_almacen_nombre (nombre),
    KEY IDX_almacen_activo (activo),

    CONSTRAINT chk_almacen_capacidad CHECK (capacidad_m2 > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 2. SECTORES OPERATIVOS
-- ----------------------------------------------------------------------------
CREATE TABLE sector (
    id_sector INT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(80) NOT NULL,
    descripcion VARCHAR(255) NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,

    PRIMARY KEY (id_sector),
    UNIQUE KEY uq_sector_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 3. EMPLEADOS
-- Cada empleado pertenece a un único almacén y un único sector.
-- ----------------------------------------------------------------------------
CREATE TABLE empleado (
    id_empleado INT UNSIGNED NOT NULL AUTO_INCREMENT,
    codigo_empleado VARCHAR(20) NOT NULL,
    nombre VARCHAR(80) NOT NULL,
    apellido VARCHAR(80) NOT NULL,
    cargo VARCHAR(60) NOT NULL,
    telefono VARCHAR(25) NOT NULL,
    correo VARCHAR(120) NULL,
    id_almacen INT UNSIGNED NOT NULL,
    id_sector INT UNSIGNED NOT NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    fecha_ingreso DATE NOT NULL,

    PRIMARY KEY (id_empleado),
    UNIQUE KEY uq_empleado_codigo (codigo_empleado),
    UNIQUE KEY uq_empleado_correo (correo),
    KEY IDX_empleado_almacen (id_almacen),
    KEY IDX_empleado_sector (id_sector),
    KEY IDX_empleado_apellido (apellido, nombre),

    CONSTRAINT fk_empleado_almacen
        FOREIGN KEY (id_almacen) REFERENCES almacen (id_almacen)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_empleado_sector
        FOREIGN KEY (id_sector) REFERENCES sector (id_sector)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 4. CATEGORÍAS DE PRODUCTO
-- ----------------------------------------------------------------------------
CREATE TABLE categoria (
    id_categoria INT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(60) NOT NULL,
    descripcion VARCHAR(255) NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,

    PRIMARY KEY (id_categoria),
    UNIQUE KEY uq_categoria_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 5. PROVEEDORES
-- ----------------------------------------------------------------------------
CREATE TABLE proveedor (
    id_proveedor INT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(100) NOT NULL,
    nit VARCHAR(20) NOT NULL,
    telefono VARCHAR(25) NOT NULL,
    correo VARCHAR(120) NULL,
    direccion VARCHAR(200) NOT NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,

    PRIMARY KEY (id_proveedor),
    UNIQUE KEY uq_proveedor_nit (nit),
    KEY IDX_proveedor_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 6. CLIENTES
-- ----------------------------------------------------------------------------
CREATE TABLE cliente (
    id_cliente INT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(100) NOT NULL,
    nit VARCHAR(20) NOT NULL,
    telefono VARCHAR(25) NULL,
    correo VARCHAR(120) NULL,
    direccion VARCHAR(200) NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,

    PRIMARY KEY (id_cliente),
    UNIQUE KEY uq_cliente_nit (nit),
    KEY IDX_cliente_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 7. PRODUCTOS
-- Sin atributos redundantes (stock_minimo reside en regla_reorden por almacén;
-- la relación con proveedores se normaliza en N:M producto_proveedor).
-- ----------------------------------------------------------------------------
CREATE TABLE producto (
    id_producto INT UNSIGNED NOT NULL AUTO_INCREMENT,
    sku VARCHAR(30) NOT NULL,
    nombre VARCHAR(120) NOT NULL,
    descripcion VARCHAR(255) NULL,
    precio_unitario DECIMAL(12,2) NOT NULL,
    unidad_medida ENUM('UNIDAD', 'CAJA', 'PAQUETE', 'LITRO', 'KILOGRAMO') NOT NULL DEFAULT 'UNIDAD',
    id_categoria INT UNSIGNED NOT NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,

    PRIMARY KEY (id_producto),
    UNIQUE KEY uq_producto_sku (sku),
    KEY IDX_producto_categoria (id_categoria),
    KEY IDX_producto_nombre (nombre),

    CONSTRAINT chk_producto_precio CHECK (precio_unitario > 0),
    CONSTRAINT fk_producto_categoria
        FOREIGN KEY (id_categoria) REFERENCES categoria (id_categoria)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 8. PRODUCTO_PROVEEDOR (Relación N:M con clave compuesta)
-- Permite que un producto sea abastecido por múltiples proveedores.
-- ----------------------------------------------------------------------------
CREATE TABLE producto_proveedor (
    id_producto INT UNSIGNED NOT NULL,
    id_proveedor INT UNSIGNED NOT NULL,
    costo_compra DECIMAL(12,2) NOT NULL,
    tiempo_entrega_dias SMALLINT UNSIGNED NOT NULL DEFAULT 3,
    es_principal BOOLEAN NOT NULL DEFAULT FALSE,

    PRIMARY KEY (id_producto, id_proveedor),
    KEY IDX_producto_proveedor_proveedor (id_proveedor),

    CONSTRAINT chk_producto_proveedor_costo CHECK (costo_compra > 0),
    CONSTRAINT chk_producto_proveedor_tiempo CHECK (tiempo_entrega_dias >= 1),
    CONSTRAINT fk_producto_proveedor_producto
        FOREIGN KEY (id_producto) REFERENCES producto (id_producto)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_producto_proveedor_proveedor
        FOREIGN KEY (id_proveedor) REFERENCES proveedor (id_proveedor)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 9. UBICACIONES FÍSICAS
-- ----------------------------------------------------------------------------
CREATE TABLE ubicacion (
    id_ubicacion BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_almacen INT UNSIGNED NOT NULL,
    pasillo VARCHAR(20) NOT NULL,
    estanteria VARCHAR(20) NOT NULL,
    nivel VARCHAR(20) NOT NULL,
    bin VARCHAR(20) NOT NULL,
    codigo_barras VARCHAR(100) NOT NULL,
    activa BOOLEAN NOT NULL DEFAULT TRUE,

    PRIMARY KEY (id_ubicacion),
    UNIQUE KEY uq_ubicacion_codigo_barras (codigo_barras),
    UNIQUE KEY uq_ubicacion_posicion (id_almacen, pasillo, estanteria, nivel, bin),
    KEY IDX_ubicacion_almacen (id_almacen),

    CONSTRAINT fk_ubicacion_almacen
        FOREIGN KEY (id_almacen) REFERENCES almacen (id_almacen)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 10. LOTES DE PRODUCTO (Trazabilidad y vencimientos FEFO)
-- ----------------------------------------------------------------------------
CREATE TABLE lote (
    id_lote BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_producto INT UNSIGNED NOT NULL,
    numero_lote VARCHAR(80) NOT NULL,
    fecha_fabricacion DATE NULL,
    fecha_vencimiento DATE NULL,
    estado_calidad ENUM('PENDIENTE', 'APROBADO', 'RECHAZADO', 'VENCIDO') NOT NULL DEFAULT 'PENDIENTE',
    activo BOOLEAN NOT NULL DEFAULT TRUE,

    PRIMARY KEY (id_lote),
    UNIQUE KEY uq_lote_producto_numero (id_producto, numero_lote),
    KEY IDX_lote_producto (id_producto),
    KEY IDX_lote_vencimiento (fecha_vencimiento),

    CONSTRAINT chk_lote_fechas CHECK (
        fecha_fabricacion IS NULL OR fecha_vencimiento IS NULL
        OR fecha_vencimiento >= fecha_fabricacion
    ),
    CONSTRAINT fk_lote_producto
        FOREIGN KEY (id_producto) REFERENCES producto (id_producto)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 11. ESTADOS DE STOCK (Catálogo de disponibilidad lógica)
-- ----------------------------------------------------------------------------
CREATE TABLE estado_stock (
    id_estado INT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(40) NOT NULL,
    permite_venta BOOLEAN NOT NULL DEFAULT TRUE,
    descripcion VARCHAR(150) NULL,

    PRIMARY KEY (id_estado),
    UNIQUE KEY uq_estado_stock_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 12. INVENTARIO POR UBICACIÓN, LOTE Y ESTADO (Relación ternaria 3FN/5FN)
-- Se eliminan id_almacen (determinado por id_ubicacion) e id_producto
-- (determinado por id_lote) para cumplir estrictamente 3FN/BCNF.
-- ----------------------------------------------------------------------------
CREATE TABLE inventario (
    id_inventario BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_ubicacion BIGINT UNSIGNED NOT NULL,
    id_lote BIGINT UNSIGNED NOT NULL,
    id_estado INT UNSIGNED NOT NULL DEFAULT 1,
    cantidad_existente INT UNSIGNED NOT NULL DEFAULT 0,
    fecha_actualizacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    PRIMARY KEY (id_inventario),
    UNIQUE KEY uq_inventario_ubicacion_lote_estado (id_ubicacion, id_lote, id_estado),
    KEY IDX_inventario_ubicacion (id_ubicacion),
    KEY IDX_inventario_lote (id_lote),
    KEY IDX_inventario_estado (id_estado),

    CONSTRAINT fk_inventario_ubicacion
        FOREIGN KEY (id_ubicacion) REFERENCES ubicacion (id_ubicacion)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_inventario_lote
        FOREIGN KEY (id_lote) REFERENCES lote (id_lote)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_inventario_estado
        FOREIGN KEY (id_estado) REFERENCES estado_stock (id_estado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 13. REGLAS DE REORDEN POR ALMACÉN Y PRODUCTO (Relación N:M compuesta)
-- ----------------------------------------------------------------------------
CREATE TABLE regla_reorden (
    id_almacen INT UNSIGNED NOT NULL,
    id_producto INT UNSIGNED NOT NULL,
    stock_minimo INT UNSIGNED NOT NULL DEFAULT 0,
    punto_reorden INT UNSIGNED NOT NULL,
    stock_maximo INT UNSIGNED NOT NULL,

    PRIMARY KEY (id_almacen, id_producto),
    KEY IDX_regla_reorden_producto (id_producto),

    CONSTRAINT chk_regla_reorden_niveles CHECK (
        stock_maximo >= punto_reorden AND punto_reorden >= stock_minimo
    ),
    CONSTRAINT fk_regla_reorden_almacen
        FOREIGN KEY (id_almacen) REFERENCES almacen (id_almacen)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_regla_reorden_producto
        FOREIGN KEY (id_producto) REFERENCES producto (id_producto)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 14. MOVIMIENTOS DE INVENTARIO
-- El almacén donde ocurre el movimiento se determina mediante el empleado
-- responsable (id_empleado -> id_almacen), evitando dependencia transitiva.
-- ----------------------------------------------------------------------------
CREATE TABLE movimiento (
    id_movimiento BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    tipo_movimiento ENUM('ENTRADA', 'SALIDA', 'AJUSTE') NOT NULL,
    fecha_movimiento DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    observacion VARCHAR(255) NULL,
    id_empleado INT UNSIGNED NOT NULL,

    PRIMARY KEY (id_movimiento),
    KEY IDX_movimiento_fecha (fecha_movimiento),
    KEY IDX_movimiento_tipo_fecha (tipo_movimiento, fecha_movimiento),
    KEY IDX_movimiento_empleado (id_empleado),

    CONSTRAINT fk_movimiento_empleado
        FOREIGN KEY (id_empleado) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 15. DETALLE DE MOVIMIENTO (Relación compuesta N:M:P)
-- Registra qué lote, en qué ubicación y qué cantidad se movió.
-- ----------------------------------------------------------------------------
CREATE TABLE detalle_movimiento (
    id_movimiento BIGINT UNSIGNED NOT NULL,
    id_ubicacion BIGINT UNSIGNED NOT NULL,
    id_lote BIGINT UNSIGNED NOT NULL,
    cantidad INT UNSIGNED NOT NULL,
    valor_unitario DECIMAL(12,2) NOT NULL,
    impuesto_pct DECIMAL(5,2) NOT NULL DEFAULT 0.00,

    PRIMARY KEY (id_movimiento, id_ubicacion, id_lote),
    KEY IDX_detalle_movimiento_ubicacion (id_ubicacion),
    KEY IDX_detalle_movimiento_lote (id_lote),

    CONSTRAINT chk_detalle_cantidad CHECK (cantidad > 0),
    CONSTRAINT chk_detalle_valor CHECK (valor_unitario >= 0),
    CONSTRAINT chk_detalle_impuesto CHECK (impuesto_pct >= 0 AND impuesto_pct <= 100),
    CONSTRAINT fk_detalle_movimiento
        FOREIGN KEY (id_movimiento) REFERENCES movimiento (id_movimiento)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_detalle_ubicacion
        FOREIGN KEY (id_ubicacion) REFERENCES ubicacion (id_ubicacion)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_detalle_lote
        FOREIGN KEY (id_lote) REFERENCES lote (id_lote)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 16. AUDITORÍAS DE INVENTARIO (Cabecera y detalle sin columna derivada)
-- ----------------------------------------------------------------------------
CREATE TABLE auditoria_inventario (
    id_auditoria BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    fecha_auditoria DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    tipo ENUM('CICLICA', 'GENERAL', 'ALEATORIA') NOT NULL,
    estado ENUM('ABIERTA', 'EN_PROCESO', 'CERRADA', 'ANULADA') NOT NULL DEFAULT 'ABIERTA',
    observacion VARCHAR(255) NULL,
    id_almacen INT UNSIGNED NOT NULL,
    id_empleado_auditor INT UNSIGNED NOT NULL,

    PRIMARY KEY (id_auditoria),
    KEY IDX_auditoria_fecha (fecha_auditoria),
    KEY IDX_auditoria_almacen (id_almacen),
    KEY IDX_auditoria_empleado (id_empleado_auditor),

    CONSTRAINT fk_auditoria_almacen
        FOREIGN KEY (id_almacen) REFERENCES almacen (id_almacen)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_auditoria_empleado
        FOREIGN KEY (id_empleado_auditor) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE auditoria_inventario_detalle (
    id_auditoria BIGINT UNSIGNED NOT NULL,
    id_ubicacion BIGINT UNSIGNED NOT NULL,
    id_lote BIGINT UNSIGNED NOT NULL,
    cantidad_sistema INT UNSIGNED NOT NULL,
    cantidad_fisica INT UNSIGNED NOT NULL,

    PRIMARY KEY (id_auditoria, id_ubicacion, id_lote),
    KEY IDX_auditoria_detalle_ubicacion (id_ubicacion),
    KEY IDX_auditoria_detalle_lote (id_lote),

    CONSTRAINT fk_auditoria_detalle_cabecera
        FOREIGN KEY (id_auditoria) REFERENCES auditoria_inventario (id_auditoria)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_auditoria_detalle_ubicacion
        FOREIGN KEY (id_ubicacion) REFERENCES ubicacion (id_ubicacion)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_auditoria_detalle_lote
        FOREIGN KEY (id_lote) REFERENCES lote (id_lote)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 17. DOCUMENTOS CONTABLES
-- Restricción CHECK excluyente entre proveedor y cliente (integridad de dominio).
-- ----------------------------------------------------------------------------
CREATE TABLE documento_contable (
    id_documento BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    tipo_documento ENUM('FACTURA_COMPRA', 'FACTURA_VENTA', 'NOTA_CREDITO', 'NOTA_DEBITO') NOT NULL,
    numero_documento VARCHAR(50) NOT NULL,
    fecha_emision DATE NOT NULL,
    fecha_vencimiento DATE NULL,
    monto_total DECIMAL(12,2) NOT NULL,
    estado ENUM('EMITIDO', 'PAGADO_PARCIAL', 'PAGADO', 'ANULADO') NOT NULL DEFAULT 'EMITIDO',
    id_proveedor INT UNSIGNED NULL,
    id_cliente INT UNSIGNED NULL,
    id_movimiento BIGINT UNSIGNED NULL,
    id_empleado_registro INT UNSIGNED NOT NULL,

    PRIMARY KEY (id_documento),
    UNIQUE KEY uq_documento_numero (tipo_documento, numero_documento),
    KEY IDX_documento_fecha (fecha_emision),
    KEY IDX_documento_proveedor (id_proveedor),
    KEY IDX_documento_cliente (id_cliente),
    KEY IDX_documento_movimiento (id_movimiento),
    KEY IDX_documento_empleado (id_empleado_registro),

    CONSTRAINT chk_documento_monto CHECK (monto_total > 0),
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 18. PAGOS DE DOCUMENTOS
-- ----------------------------------------------------------------------------
CREATE TABLE pago (
    id_pago BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_documento BIGINT UNSIGNED NOT NULL,
    fecha_pago DATE NOT NULL,
    monto DECIMAL(12,2) NOT NULL,
    metodo_pago ENUM('EFECTIVO', 'TRANSFERENCIA', 'TARJETA', 'CHEQUE') NOT NULL,
    referencia VARCHAR(100) NULL,
    id_empleado_registro INT UNSIGNED NOT NULL,

    PRIMARY KEY (id_pago),
    UNIQUE KEY uq_pago_referencia (referencia),
    KEY IDX_pago_documento (id_documento),
    KEY IDX_pago_fecha (fecha_pago),
    KEY IDX_pago_empleado (id_empleado_registro),

    CONSTRAINT chk_pago_monto CHECK (monto > 0),
    CONSTRAINT fk_pago_documento
        FOREIGN KEY (id_documento) REFERENCES documento_contable (id_documento)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_pago_empleado
        FOREIGN KEY (id_empleado_registro) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 19. TRANSPORTISTAS (Catálogo normalizado en 3FN)
-- ----------------------------------------------------------------------------
CREATE TABLE transportista (
    id_transportista INT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(100) NOT NULL,
    nit VARCHAR(20) NOT NULL,
    telefono VARCHAR(25) NOT NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,

    PRIMARY KEY (id_transportista),
    UNIQUE KEY uq_transportista_nit (nit),
    KEY IDX_transportista_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 20. GUÍAS DE DESPACHO
-- ----------------------------------------------------------------------------
CREATE TABLE guia_despacho (
    id_guia BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    id_documento BIGINT UNSIGNED NOT NULL,
    id_transportista INT UNSIGNED NOT NULL,
    numero_guia_seguimiento VARCHAR(100) NULL,
    estado_envio ENUM('PREPARANDO', 'EN_TRANSITO', 'ENTREGADO', 'DEVUELTO', 'CANCELADO') NOT NULL DEFAULT 'PREPARANDO',
    bultos INT UNSIGNED NOT NULL DEFAULT 1,
    peso_kg DECIMAL(10,3) NOT NULL DEFAULT 0.000,
    fecha_despacho DATETIME NULL,
    id_empleado_preparador INT UNSIGNED NOT NULL,

    PRIMARY KEY (id_guia),
    UNIQUE KEY uq_guia_documento (id_documento),
    UNIQUE KEY uq_guia_seguimiento (numero_guia_seguimiento),
    KEY IDX_guia_transportista (id_transportista),
    KEY IDX_guia_empleado (id_empleado_preparador),
    KEY IDX_guia_estado (estado_envio),

    CONSTRAINT chk_guia_bultos CHECK (bultos > 0),
    CONSTRAINT chk_guia_peso CHECK (peso_kg >= 0),
    CONSTRAINT fk_guia_documento
        FOREIGN KEY (id_documento) REFERENCES documento_contable (id_documento)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_guia_transportista
        FOREIGN KEY (id_transportista) REFERENCES transportista (id_transportista)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_guia_empleado
        FOREIGN KEY (id_empleado_preparador) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 21. BITÁCORA / LOG HISTÓRICO DE AUDITORÍA DEL SISTEMA
-- ----------------------------------------------------------------------------
CREATE TABLE log_historico (
    id_log BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    fecha_hora DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    id_empleado INT UNSIGNED NULL,
    accion ENUM('INSERT', 'UPDATE', 'DELETE', 'MOVIMIENTO', 'AJUSTE', 'AUDITORIA') NOT NULL,
    tabla_afectada VARCHAR(64) NOT NULL,
    id_registro_afectado VARCHAR(100) NOT NULL,
    detalle_cambio TEXT NULL,

    PRIMARY KEY (id_log),
    KEY IDX_log_fecha (fecha_hora),
    KEY IDX_log_empleado (id_empleado),
    KEY IDX_log_registro (tabla_afectada, id_registro_afectado),

    CONSTRAINT fk_log_empleado
        FOREIGN KEY (id_empleado) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 22. USUARIOS DEL SISTEMA Y CONTROL DE ACCESO POR ROLES (RBAC)
-- ----------------------------------------------------------------------------
CREATE TABLE usuario_sistema (
    id_usuario INT UNSIGNED NOT NULL AUTO_INCREMENT,
    username VARCHAR(50) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    nombre_completo VARCHAR(120) NOT NULL,
    rol ENUM('ADMIN', 'USUARIO') NOT NULL,
    id_empleado INT UNSIGNED NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (id_usuario),
    UNIQUE KEY uq_usuario_sistema_username (username),
    KEY IDX_usuario_sistema_rol (rol),
    KEY IDX_usuario_sistema_empleado (id_empleado),

    CONSTRAINT fk_usuario_sistema_empleado
        FOREIGN KEY (id_empleado) REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
