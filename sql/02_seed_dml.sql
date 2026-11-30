-- ============================================================================
-- UNIVERSIDAD NUR - BASE DE DATOS I
-- Proyecto Semestral: Sistema de Gestión de Almacenes (WMS)
-- Archivo: sql/02_seed_dml.sql
-- Motor: MySQL 8.0+
-- Descripción: Carga inicial consistente y sincronizada con data/*.csv.
--              Ejecutar después de sql/01_schema_ddl.sql y antes de 03.
-- ============================================================================

USE mini_mundo_almacen;

-- ALMACEN (3 registros)
INSERT INTO almacen (id_almacen, codigo, nombre, direccion, capacidad_m2, activo) VALUES
    (1, 'ALM-CEN', 'Almacén Central', 'Avenida Principal 123', 1200.00, TRUE),
    (2, 'ALM-NOR', 'Almacén Norte', 'Calle Norte 45', 750.00, TRUE),
    (3, 'ALM-SUR', 'Almacén Sur', 'Carretera Sur km 8', 900.00, TRUE);

-- SECTOR (4 registros)
INSERT INTO sector (id_sector, nombre, descripcion, activo) VALUES
    (1, 'Operaciones', 'Supervisión general y coordinación operativa', TRUE),
    (2, 'Recepción', 'Descarga, inspección y registro de ingresos', TRUE),
    (3, 'Despacho', 'Picking, embalaje y despacho de mercadería', TRUE),
    (4, 'Control de Calidad', 'Verificación de lotes, vencimientos y auditoría', TRUE);

-- EMPLEADO (6 registros)
INSERT INTO empleado (id_empleado, codigo_empleado, nombre, apellido, cargo, telefono, correo, id_almacen, id_sector, activo, fecha_ingreso) VALUES
    (1, 'EMP-001', 'Ana', 'Pérez', 'Administradora', '555-0101', 'ana.perez@wms-almacen.local', 1, 1, TRUE, '2023-01-15'),
    (2, 'EMP-002', 'Luis', 'García', 'Almacenista', '555-0102', 'luis.garcia@wms-almacen.local', 1, 2, TRUE, '2023-03-10'),
    (3, 'EMP-003', 'María', 'López', 'Supervisora', '555-0103', 'maria.lopez@wms-almacen.local', 2, 1, TRUE, '2023-05-20'),
    (4, 'EMP-004', 'Carlos', 'Rojas', 'Almacenista', '555-0104', 'carlos.rojas@wms-almacen.local', 2, 3, TRUE, '2024-02-01'),
    (5, 'EMP-005', 'Elena', 'Mendoza', 'Encargada', '555-0105', 'elena.mendoza@wms-almacen.local', 3, 4, TRUE, '2024-04-12'),
    (6, 'EMP-006', 'Jorge', 'Díaz', 'Almacenista', '555-0106', 'jorge.diaz@wms-almacen.local', 3, 3, TRUE, '2024-08-05');

-- CATEGORIA (3 registros)
INSERT INTO categoria (id_categoria, nombre, descripcion, activo) VALUES
    (1, 'Bebidas', 'Aguas, jugos, lácteos y otras bebidas', TRUE),
    (2, 'Limpieza', 'Productos para limpieza e higiene del hogar', TRUE),
    (3, 'Abarrotes', 'Alimentos secos, enlatados y productos de despensa', TRUE);

-- PROVEEDOR (5 registros)
INSERT INTO proveedor (id_proveedor, nombre, nit, telefono, correo, direccion, activo) VALUES
    (1, 'Distribuidora Andina', 'NIT-100001', '555-1001', 'ventas@andina.local', 'Avenida Industrial 100', TRUE),
    (2, 'Bebidas del Valle', 'NIT-100002', '555-1002', 'pedidos@delvalle.local', 'Calle de las Bebidas 200', TRUE),
    (3, 'Limpieza Total', 'NIT-100003', '555-1003', 'contacto@limpiezatotal.local', 'Parque Industrial 300', TRUE),
    (4, 'Abarrotes Central', 'NIT-100004', '555-1004', 'comercial@abarrotescentral.local', 'Avenida del Mercado 400', TRUE),
    (5, 'Proveedora Universal', 'NIT-100005', '555-1005', 'soporte@universal.local', 'Calle Comercio 500', TRUE);

-- CLIENTE (4 registros)
INSERT INTO cliente (id_cliente, nombre, nit, telefono, correo, direccion, activo) VALUES
    (1, 'Supermercado La Estrella', 'NIT-200001', '555-2001', 'compras@laestrella.local', 'Av. Comercial 780', TRUE),
    (2, 'Minimarket El Sol', 'NIT-200002', '555-2002', 'pedidos@elsol.local', 'Calle Bolívar 230', TRUE),
    (3, 'Comercializadora Norte S.R.L.', 'NIT-200003', '555-2003', 'logistica@comnorte.local', 'Zona Norte Calle 12', TRUE),
    (4, 'Hotel Plaza Real', 'NIT-200004', '555-2004', 'abastecimiento@plazareal.local', 'Plaza Central 55', TRUE);

-- PRODUCTO (102 registros)
INSERT INTO producto (id_producto, sku, nombre, descripcion, precio_unitario, unidad_medida, id_categoria, activo) VALUES
    (1, 'SKU-0001', 'Agua mineral sin gas 600 ml', 'Línea bebidas y consumo rápido', 0.75, 'UNIDAD', 1, TRUE),
    (2, 'SKU-0002', 'Agua mineral con gas 600 ml', 'Línea bebidas y consumo rápido', 0.85, 'UNIDAD', 1, TRUE),
    (3, 'SKU-0003', 'Agua purificada 1 L', 'Línea bebidas y consumo rápido', 1.10, 'LITRO', 1, TRUE),
    (4, 'SKU-0004', 'Agua purificada 5 L', 'Línea bebidas y consumo rápido', 3.50, 'LITRO', 1, TRUE),
    (5, 'SKU-0005', 'Refresco de cola 350 ml', 'Línea bebidas y consumo rápido', 0.90, 'UNIDAD', 1, TRUE),
    (6, 'SKU-0006', 'Refresco de cola 2 L', 'Línea bebidas y consumo rápido', 2.25, 'LITRO', 1, TRUE),
    (7, 'SKU-0007', 'Refresco de naranja 350 ml', 'Línea bebidas y consumo rápido', 0.90, 'UNIDAD', 1, TRUE),
    (8, 'SKU-0008', 'Refresco de limon 350 ml', 'Línea bebidas y consumo rápido', 0.90, 'UNIDAD', 1, TRUE),
    (9, 'SKU-0009', 'Jugo de naranja 1 L', 'Línea bebidas y consumo rápido', 2.80, 'LITRO', 1, TRUE),
    (10, 'SKU-0010', 'Jugo de manzana 1 L', 'Línea bebidas y consumo rápido', 2.80, 'LITRO', 1, TRUE),
    (11, 'SKU-0011', 'Nectar de durazno 1 L', 'Línea bebidas y consumo rápido', 2.60, 'LITRO', 1, TRUE),
    (12, 'SKU-0012', 'Te frio de limon 500 ml', 'Línea bebidas y consumo rápido', 1.50, 'UNIDAD', 1, TRUE),
    (13, 'SKU-0013', 'Bebida isotonica de naranja 500 ml', 'Línea bebidas y consumo rápido', 1.70, 'UNIDAD', 1, TRUE),
    (14, 'SKU-0014', 'Bebida energetica 250 ml', 'Línea bebidas y consumo rápido', 2.20, 'UNIDAD', 1, TRUE),
    (15, 'SKU-0015', 'Leche entera 1 L', 'Línea bebidas y consumo rápido', 1.80, 'LITRO', 1, TRUE),
    (16, 'SKU-0016', 'Leche deslactosada 1 L', 'Línea bebidas y consumo rápido', 2.10, 'LITRO', 1, TRUE),
    (17, 'SKU-0017', 'Leche chocolatada 250 ml', 'Línea bebidas y consumo rápido', 0.95, 'UNIDAD', 1, TRUE),
    (18, 'SKU-0018', 'Yogur bebible de fresa 250 ml', 'Línea bebidas y consumo rápido', 0.90, 'UNIDAD', 1, TRUE),
    (19, 'SKU-0019', 'Yogur bebible natural 1 L', 'Línea bebidas y consumo rápido', 2.60, 'LITRO', 1, TRUE),
    (20, 'SKU-0020', 'Bebida de soya 1 L', 'Línea bebidas y consumo rápido', 2.80, 'LITRO', 1, TRUE),
    (21, 'SKU-0021', 'Cafe listo para beber 250 ml', 'Línea bebidas y consumo rápido', 1.60, 'UNIDAD', 1, TRUE),
    (22, 'SKU-0022', 'Te negro listo para beber 500 ml', 'Línea bebidas y consumo rápido', 1.40, 'UNIDAD', 1, TRUE),
    (23, 'SKU-0023', 'Agua de coco 330 ml', 'Línea bebidas y consumo rápido', 1.75, 'UNIDAD', 1, TRUE),
    (24, 'SKU-0024', 'Bebida de avena 1 L', 'Línea bebidas y consumo rápido', 3.20, 'LITRO', 1, TRUE),
    (25, 'SKU-0025', 'Refresco de uva 2 L', 'Línea bebidas y consumo rápido', 2.25, 'LITRO', 1, TRUE),
    (26, 'SKU-0026', 'Refresco de manzana 2 L', 'Línea bebidas y consumo rápido', 2.25, 'LITRO', 1, TRUE),
    (27, 'SKU-0027', 'Soda lima-limon 2 L', 'Línea bebidas y consumo rápido', 2.25, 'LITRO', 1, TRUE),
    (28, 'SKU-0028', 'Jarabe de frambuesa 500 ml', 'Línea bebidas y consumo rápido', 2.90, 'UNIDAD', 1, TRUE),
    (29, 'SKU-0029', 'Bebida concentrada de tamarindo 1 L', 'Línea bebidas y consumo rápido', 3.10, 'LITRO', 1, TRUE),
    (30, 'SKU-0030', 'Jugo de piña 1 L', 'Línea bebidas y consumo rápido', 2.75, 'LITRO', 1, TRUE),
    (31, 'SKU-0031', 'Jugo de tomate 1 L', 'Línea bebidas y consumo rápido', 2.50, 'LITRO', 1, TRUE),
    (32, 'SKU-0032', 'Agua tonica 1 L', 'Línea bebidas y consumo rápido', 2.30, 'LITRO', 1, TRUE),
    (33, 'SKU-0033', 'Bebida de malta 330 ml', 'Línea bebidas y consumo rápido', 1.20, 'UNIDAD', 1, TRUE),
    (34, 'SKU-0034', 'Bebida de aloe vera 500 ml', 'Línea bebidas y consumo rápido', 1.90, 'UNIDAD', 1, TRUE),
    (35, 'SKU-0035', 'Detergente en polvo 1 kg', 'Línea limpieza e higiene', 4.50, 'KILOGRAMO', 2, TRUE),
    (36, 'SKU-0036', 'Detergente liquido 1 L', 'Línea limpieza e higiene', 5.20, 'LITRO', 2, TRUE),
    (37, 'SKU-0037', 'Jabon para ropa en barra 200 g', 'Línea limpieza e higiene', 1.10, 'UNIDAD', 2, TRUE),
    (38, 'SKU-0038', 'Suavizante de ropa 1 L', 'Línea limpieza e higiene', 3.80, 'LITRO', 2, TRUE),
    (39, 'SKU-0039', 'Cloro domestico 1 L', 'Línea limpieza e higiene', 1.30, 'LITRO', 2, TRUE),
    (40, 'SKU-0040', 'Cloro domestico 2 L', 'Línea limpieza e higiene', 2.20, 'LITRO', 2, TRUE),
    (41, 'SKU-0041', 'Desinfectante de pino 1 L', 'Línea limpieza e higiene', 2.75, 'LITRO', 2, TRUE),
    (42, 'SKU-0042', 'Limpiador multiusos 1 L', 'Línea limpieza e higiene', 2.90, 'LITRO', 2, TRUE),
    (43, 'SKU-0043', 'Lavavajillas de limon 750 ml', 'Línea limpieza e higiene', 2.50, 'UNIDAD', 2, TRUE),
    (44, 'SKU-0044', 'Jabon liquido para manos 500 ml', 'Línea limpieza e higiene', 3.10, 'UNIDAD', 2, TRUE),
    (45, 'SKU-0045', 'Jabon de baño en barra', 'Línea limpieza e higiene', 0.90, 'UNIDAD', 2, TRUE),
    (46, 'SKU-0046', 'Limpiador de pisos de lavanda 1 L', 'Línea limpieza e higiene', 2.80, 'LITRO', 2, TRUE),
    (47, 'SKU-0047', 'Limpiavidrios 500 ml', 'Línea limpieza e higiene', 2.40, 'UNIDAD', 2, TRUE),
    (48, 'SKU-0048', 'Desengrasante de cocina 500 ml', 'Línea limpieza e higiene', 3.20, 'UNIDAD', 2, TRUE),
    (49, 'SKU-0049', 'Limpiador de inodoros 750 ml', 'Línea limpieza e higiene', 2.60, 'UNIDAD', 2, TRUE),
    (50, 'SKU-0050', 'Limpiador de baño 1 L', 'Línea limpieza e higiene', 3.00, 'LITRO', 2, TRUE),
    (51, 'SKU-0051', 'Esponja para trastes paquete de 3', 'Línea limpieza e higiene', 1.50, 'PAQUETE', 2, TRUE),
    (52, 'SKU-0052', 'Fibras abrasivas paquete de 5', 'Línea limpieza e higiene', 2.00, 'PAQUETE', 2, TRUE),
    (53, 'SKU-0053', 'Paño de microfibra', 'Línea limpieza e higiene', 2.40, 'UNIDAD', 2, TRUE),
    (54, 'SKU-0054', 'Bolsas de basura 30 L paquete de 10', 'Línea limpieza e higiene', 2.30, 'PAQUETE', 2, TRUE),
    (55, 'SKU-0055', 'Bolsas de basura 50 L paquete de 10', 'Línea limpieza e higiene', 3.20, 'PAQUETE', 2, TRUE),
    (56, 'SKU-0056', 'Toallas de papel paquete de 2 rollos', 'Línea limpieza e higiene', 2.80, 'PAQUETE', 2, TRUE),
    (57, 'SKU-0057', 'Papel higienico paquete de 4 rollos', 'Línea limpieza e higiene', 3.60, 'PAQUETE', 2, TRUE),
    (58, 'SKU-0058', 'Servilletas paquete de 100', 'Línea limpieza e higiene', 1.50, 'PAQUETE', 2, TRUE),
    (59, 'SKU-0059', 'Ambientador en aerosol 360 ml', 'Línea limpieza e higiene', 3.50, 'UNIDAD', 2, TRUE),
    (60, 'SKU-0060', 'Insecticida en aerosol 400 ml', 'Línea limpieza e higiene', 4.20, 'UNIDAD', 2, TRUE),
    (61, 'SKU-0061', 'Guantes de limpieza talla mediana', 'Línea limpieza e higiene', 2.50, 'UNIDAD', 2, TRUE),
    (62, 'SKU-0062', 'Cubeta plastica 10 L', 'Línea limpieza e higiene', 5.50, 'UNIDAD', 2, TRUE),
    (63, 'SKU-0063', 'Trapeador de algodon', 'Línea limpieza e higiene', 4.80, 'UNIDAD', 2, TRUE),
    (64, 'SKU-0064', 'Escoba de uso general', 'Línea limpieza e higiene', 4.50, 'UNIDAD', 2, TRUE),
    (65, 'SKU-0065', 'Cepillo para pisos', 'Línea limpieza e higiene', 2.70, 'UNIDAD', 2, TRUE),
    (66, 'SKU-0066', 'Gel antibacterial 500 ml', 'Línea limpieza e higiene', 3.40, 'UNIDAD', 2, TRUE),
    (67, 'SKU-0067', 'Toallitas limpiadoras paquete de 20', 'Línea limpieza e higiene', 2.20, 'PAQUETE', 2, TRUE),
    (68, 'SKU-0068', 'Arroz grano largo 1 kg', 'Línea despensa y abarrotes', 1.60, 'KILOGRAMO', 3, TRUE),
    (69, 'SKU-0069', 'Arroz grano largo 5 kg', 'Línea despensa y abarrotes', 7.40, 'KILOGRAMO', 3, TRUE),
    (70, 'SKU-0070', 'Frijol negro 1 kg', 'Línea despensa y abarrotes', 2.80, 'KILOGRAMO', 3, TRUE),
    (71, 'SKU-0071', 'Frijol rojo 1 kg', 'Línea despensa y abarrotes', 3.10, 'KILOGRAMO', 3, TRUE),
    (72, 'SKU-0072', 'Lenteja 1 kg', 'Línea despensa y abarrotes', 2.50, 'KILOGRAMO', 3, TRUE),
    (73, 'SKU-0073', 'Garbanzos 1 kg', 'Línea despensa y abarrotes', 2.70, 'KILOGRAMO', 3, TRUE),
    (74, 'SKU-0074', 'Azucar blanca 1 kg', 'Línea despensa y abarrotes', 1.40, 'KILOGRAMO', 3, TRUE),
    (75, 'SKU-0075', 'Harina de trigo 1 kg', 'Línea despensa y abarrotes', 1.50, 'KILOGRAMO', 3, TRUE),
    (76, 'SKU-0076', 'Harina de maiz 1 kg', 'Línea despensa y abarrotes', 1.60, 'KILOGRAMO', 3, TRUE),
    (77, 'SKU-0077', 'Pasta espagueti 500 g', 'Línea despensa y abarrotes', 1.20, 'UNIDAD', 3, TRUE),
    (78, 'SKU-0078', 'Pasta codito 500 g', 'Línea despensa y abarrotes', 1.20, 'UNIDAD', 3, TRUE),
    (79, 'SKU-0079', 'Avena en hojuelas 500 g', 'Línea despensa y abarrotes', 1.90, 'UNIDAD', 3, TRUE),
    (80, 'SKU-0080', 'Sal yodada 1 kg', 'Línea despensa y abarrotes', 0.80, 'KILOGRAMO', 3, TRUE),
    (81, 'SKU-0081', 'Aceite vegetal 1 L', 'Línea despensa y abarrotes', 3.20, 'LITRO', 3, TRUE),
    (82, 'SKU-0082', 'Aceite de oliva 500 ml', 'Línea despensa y abarrotes', 6.50, 'UNIDAD', 3, TRUE),
    (83, 'SKU-0083', 'Atun en agua 140 g', 'Línea despensa y abarrotes', 1.75, 'UNIDAD', 3, TRUE),
    (84, 'SKU-0084', 'Sardina en tomate 155 g', 'Línea despensa y abarrotes', 1.50, 'UNIDAD', 3, TRUE),
    (85, 'SKU-0085', 'Maiz enlatado 300 g', 'Línea despensa y abarrotes', 1.20, 'UNIDAD', 3, TRUE),
    (86, 'SKU-0086', 'Frijoles refritos 430 g', 'Línea despensa y abarrotes', 1.90, 'UNIDAD', 3, TRUE),
    (87, 'SKU-0087', 'Salsa de tomate 350 g', 'Línea despensa y abarrotes', 1.35, 'UNIDAD', 3, TRUE),
    (88, 'SKU-0088', 'Mayonesa 390 g', 'Línea despensa y abarrotes', 2.80, 'UNIDAD', 3, TRUE),
    (89, 'SKU-0089', 'Mostaza 200 g', 'Línea despensa y abarrotes', 1.50, 'UNIDAD', 3, TRUE),
    (90, 'SKU-0090', 'Galletas saladas 300 g', 'Línea despensa y abarrotes', 1.60, 'UNIDAD', 3, TRUE),
    (91, 'SKU-0091', 'Galletas dulces 250 g', 'Línea despensa y abarrotes', 1.80, 'UNIDAD', 3, TRUE),
    (92, 'SKU-0092', 'Cereal de maiz 500 g', 'Línea despensa y abarrotes', 3.80, 'CAJA', 3, TRUE),
    (93, 'SKU-0093', 'Cafe molido 250 g', 'Línea despensa y abarrotes', 4.20, 'UNIDAD', 3, TRUE),
    (94, 'SKU-0094', 'Chocolate en polvo 400 g', 'Línea despensa y abarrotes', 3.60, 'UNIDAD', 3, TRUE),
    (95, 'SKU-0095', 'Miel de abeja 500 g', 'Línea despensa y abarrotes', 5.50, 'UNIDAD', 3, TRUE),
    (96, 'SKU-0096', 'Mermelada de fresa 300 g', 'Línea despensa y abarrotes', 2.60, 'UNIDAD', 3, TRUE),
    (97, 'SKU-0097', 'Pan de molde 500 g', 'Línea despensa y abarrotes', 2.20, 'UNIDAD', 3, TRUE),
    (98, 'SKU-0098', 'Leche en polvo 400 g', 'Línea despensa y abarrotes', 5.10, 'UNIDAD', 3, TRUE),
    (99, 'SKU-0099', 'Sopa instantanea de pollo 70 g', 'Línea despensa y abarrotes', 0.75, 'UNIDAD', 3, TRUE),
    (100, 'SKU-0100', 'Pasta de tomate 210 g', 'Línea despensa y abarrotes', 1.10, 'UNIDAD', 3, TRUE),
    (101, 'SKU-0101', 'Refresco de guaraná edición 2023', 'Producto descontinuado histórico', 1.00, 'UNIDAD', 1, FALSE),
    (102, 'SKU-0102', 'Detergente fórmula anterior 500 g', 'Producto reemplazado de catálogo', 2.10, 'UNIDAD', 2, FALSE);

-- PRODUCTO_PROVEEDOR (108 registros)
INSERT INTO producto_proveedor (id_producto, id_proveedor, costo_compra, tiempo_entrega_dias, es_principal) VALUES
    (1, 2, 0.49, 2, TRUE),
    (2, 2, 0.55, 2, TRUE),
    (3, 2, 0.72, 2, TRUE),
    (4, 2, 2.27, 2, TRUE),
    (5, 2, 0.59, 2, TRUE),
    (6, 2, 1.46, 2, TRUE),
    (7, 2, 0.59, 2, TRUE),
    (8, 2, 0.59, 2, TRUE),
    (9, 2, 1.82, 2, TRUE),
    (10, 2, 1.82, 2, TRUE),
    (11, 2, 1.69, 2, TRUE),
    (12, 2, 0.98, 2, TRUE),
    (13, 2, 1.10, 2, TRUE),
    (14, 2, 1.43, 2, TRUE),
    (15, 1, 1.17, 2, TRUE),
    (16, 1, 1.37, 2, TRUE),
    (17, 1, 0.62, 2, TRUE),
    (18, 1, 0.59, 2, TRUE),
    (19, 1, 1.69, 2, TRUE),
    (20, 5, 1.82, 3, TRUE),
    (21, 5, 1.04, 3, TRUE),
    (22, 2, 0.91, 2, TRUE),
    (23, 5, 1.14, 3, TRUE),
    (24, 5, 2.08, 3, TRUE),
    (25, 2, 1.46, 2, TRUE),
    (26, 2, 1.46, 2, TRUE),
    (27, 2, 1.46, 2, TRUE),
    (28, 2, 1.89, 2, TRUE),
    (29, 2, 2.02, 2, TRUE),
    (30, 2, 1.79, 2, TRUE),
    (31, 5, 1.62, 3, TRUE),
    (32, 2, 1.49, 2, TRUE),
    (33, 2, 0.78, 2, TRUE),
    (34, 5, 1.23, 3, TRUE),
    (35, 3, 2.93, 3, TRUE),
    (36, 3, 3.38, 3, TRUE),
    (37, 3, 0.72, 3, TRUE),
    (38, 3, 2.47, 3, TRUE),
    (39, 3, 0.85, 3, TRUE),
    (40, 3, 1.43, 3, TRUE),
    (41, 3, 1.79, 3, TRUE),
    (42, 3, 1.89, 3, TRUE),
    (43, 3, 1.62, 3, TRUE),
    (44, 3, 2.02, 3, TRUE),
    (45, 5, 0.59, 3, TRUE),
    (46, 3, 1.82, 3, TRUE),
    (47, 3, 1.56, 3, TRUE),
    (48, 3, 2.08, 3, TRUE),
    (49, 3, 1.69, 3, TRUE),
    (50, 3, 1.95, 3, TRUE),
    (51, 5, 0.98, 3, TRUE),
    (52, 5, 1.30, 3, TRUE),
    (53, 5, 1.56, 3, TRUE),
    (54, 5, 1.49, 3, TRUE),
    (55, 5, 2.08, 3, TRUE),
    (56, 5, 1.82, 3, TRUE),
    (57, 5, 2.34, 3, TRUE),
    (58, 5, 0.98, 3, TRUE),
    (59, 3, 2.27, 3, TRUE),
    (60, 3, 2.73, 3, TRUE),
    (61, 5, 1.62, 3, TRUE),
    (62, 5, 3.58, 3, TRUE),
    (63, 5, 3.12, 3, TRUE),
    (64, 5, 2.93, 3, TRUE),
    (65, 5, 1.76, 3, TRUE),
    (66, 5, 2.21, 3, TRUE),
    (67, 5, 1.43, 3, TRUE),
    (68, 4, 1.04, 2, TRUE),
    (69, 4, 4.81, 2, TRUE),
    (70, 4, 1.82, 2, TRUE),
    (71, 4, 2.02, 2, TRUE),
    (72, 4, 1.62, 2, TRUE),
    (73, 4, 1.76, 2, TRUE),
    (74, 4, 0.91, 2, TRUE),
    (75, 4, 0.98, 2, TRUE),
    (76, 4, 1.04, 2, TRUE),
    (77, 4, 0.78, 2, TRUE),
    (78, 4, 0.78, 2, TRUE),
    (79, 4, 1.23, 2, TRUE),
    (80, 4, 0.52, 2, TRUE),
    (81, 4, 2.08, 2, TRUE),
    (82, 5, 4.23, 3, TRUE),
    (83, 4, 1.14, 2, TRUE),
    (84, 4, 0.98, 2, TRUE),
    (85, 4, 0.78, 2, TRUE),
    (86, 4, 1.23, 2, TRUE),
    (87, 4, 0.88, 2, TRUE),
    (88, 5, 1.82, 3, TRUE),
    (89, 5, 0.98, 3, TRUE),
    (90, 4, 1.04, 2, TRUE),
    (91, 4, 1.17, 2, TRUE),
    (92, 5, 2.47, 3, TRUE),
    (93, 4, 2.73, 2, TRUE),
    (94, 5, 2.34, 3, TRUE),
    (95, 5, 3.58, 3, TRUE),
    (96, 5, 1.69, 3, TRUE),
    (97, 4, 1.43, 2, TRUE),
    (98, 5, 3.31, 3, TRUE),
    (99, 4, 0.49, 2, TRUE),
    (100, 4, 0.72, 2, TRUE),
    (101, 2, 0.60, 5, TRUE),
    (102, 3, 1.40, 5, TRUE),
    (1, 1, 0.50, 3, FALSE),
    (5, 5, 0.60, 4, FALSE),
    (15, 5, 1.30, 3, FALSE),
    (35, 5, 3.25, 4, FALSE),
    (68, 1, 1.12, 3, FALSE),
    (81, 5, 2.25, 4, FALSE);

-- UBICACION (10 registros)
INSERT INTO ubicacion (id_ubicacion, id_almacen, pasillo, estanteria, nivel, bin, codigo_barras, activa) VALUES
    (1, 1, 'A', '01', 'N1', 'B01', 'UBI-CEN-A01-N1-B01', TRUE),
    (2, 1, 'A', '01', 'N2', 'B02', 'UBI-CEN-A01-N2-B02', TRUE),
    (3, 1, 'B', '02', 'N1', 'B01', 'UBI-CEN-B02-N1-B01', TRUE),
    (4, 1, 'C', '03', 'N1', 'B03', 'UBI-CEN-C03-N1-B03', TRUE),
    (5, 2, 'A', '01', 'N1', 'B01', 'UBI-NOR-A01-N1-B01', TRUE),
    (6, 2, 'B', '02', 'N2', 'B01', 'UBI-NOR-B02-N2-B01', TRUE),
    (7, 2, 'C', '01', 'N1', 'B02', 'UBI-NOR-C01-N1-B02', TRUE),
    (8, 3, 'A', '01', 'N1', 'B01', 'UBI-SUR-A01-N1-B01', TRUE),
    (9, 3, 'B', '01', 'N2', 'B02', 'UBI-SUR-B01-N2-B02', TRUE),
    (10, 3, 'C', '02', 'N1', 'B01', 'UBI-SUR-C02-N1-B01', TRUE);

-- LOTE (16 registros)
INSERT INTO lote (id_lote, id_producto, numero_lote, fecha_fabricacion, fecha_vencimiento, estado_calidad, activo) VALUES
    (1, 1, 'L-AGU-2026-01', '2026-08-15', '2027-08-15', 'APROBADO', TRUE),
    (2, 1, 'L-AGU-2026-02', '2026-06-01', '2026-12-18', 'APROBADO', TRUE),
    (3, 15, 'L-LEC-2026-01', '2026-10-20', '2026-12-12', 'APROBADO', TRUE),
    (4, 15, 'L-LEC-2026-02', '2026-11-10', '2027-03-10', 'PENDIENTE', TRUE),
    (5, 35, 'L-DET-2026-01', '2026-05-01', '2028-05-01', 'APROBADO', TRUE),
    (6, 39, 'L-CLO-2026-01', '2026-04-10', '2027-10-10', 'APROBADO', TRUE),
    (7, 68, 'L-ARR-2026-01', '2026-07-01', '2027-07-01', 'APROBADO', TRUE),
    (8, 81, 'L-ACE-2026-01', '2026-06-15', '2027-06-15', 'APROBADO', TRUE),
    (9, 83, 'L-ATU-2026-01', '2026-03-01', '2028-03-01', 'APROBADO', TRUE),
    (10, 93, 'L-CAF-2026-01', '2026-09-01', '2026-12-22', 'APROBADO', TRUE),
    (11, 5, 'L-COL-2026-01', '2026-08-01', '2027-06-01', 'APROBADO', TRUE),
    (12, 6, 'L-COL2L-2026-01', '2026-08-01', '2027-06-01', 'APROBADO', TRUE),
    (13, 18, 'L-YOG-2026-VENC', '2026-09-01', '2026-11-10', 'VENCIDO', TRUE),
    (14, 97, 'L-PAN-2026-VENC', '2026-10-01', '2026-10-28', 'VENCIDO', TRUE),
    (15, 74, 'L-AZU-2026-01', '2026-07-20', '2027-11-20', 'APROBADO', TRUE),
    (16, 41, 'L-PIN-2026-01', '2026-09-15', '2027-09-15', 'APROBADO', TRUE);

-- ESTADO_STOCK (4 registros)
INSERT INTO estado_stock (id_estado, nombre, permite_venta, descripcion) VALUES
    (1, 'DISPONIBLE', TRUE, 'Stock apto para venta y despacho inmediato'),
    (2, 'DANADO', FALSE, 'Mercadería con empaque o contenido dañado'),
    (3, 'RESERVADO', FALSE, 'Stock comprometido en órdenes de despacho'),
    (4, 'CUARENTENA', FALSE, 'Lote retenido por control de calidad');

-- INVENTARIO (24 registros)
INSERT INTO inventario (id_ubicacion, id_lote, id_estado, cantidad_existente) VALUES
    (1, 1, 1, 120),
    (1, 2, 1, 45),
    (2, 3, 1, 8),
    (2, 4, 4, 30),
    (2, 13, 4, 12),
    (3, 5, 1, 55),
    (3, 6, 1, 40),
    (3, 6, 2, 4),
    (3, 16, 1, 16),
    (4, 7, 1, 90),
    (4, 8, 1, 35),
    (4, 15, 1, 65),
    (5, 1, 1, 60),
    (5, 11, 1, 80),
    (6, 7, 1, 10),
    (6, 9, 1, 25),
    (6, 9, 3, 10),
    (7, 16, 1, 28),
    (8, 12, 1, 32),
    (8, 10, 1, 4),
    (9, 5, 1, 22),
    (9, 8, 1, 7),
    (10, 14, 2, 6),
    (10, 15, 1, 42);

-- REGLA_REORDEN (14 registros)
INSERT INTO regla_reorden (id_almacen, id_producto, stock_minimo, punto_reorden, stock_maximo) VALUES
    (1, 1, 20, 40, 300),
    (1, 15, 15, 25, 150),
    (1, 35, 10, 20, 120),
    (1, 39, 12, 25, 150),
    (1, 68, 20, 40, 250),
    (1, 81, 10, 20, 100),
    (2, 1, 15, 30, 200),
    (2, 5, 20, 35, 200),
    (2, 68, 15, 30, 180),
    (2, 83, 10, 20, 120),
    (3, 5, 15, 30, 180),
    (3, 6, 12, 24, 150),
    (3, 81, 10, 15, 100),
    (3, 93, 6, 12, 80);

-- MOVIMIENTO (18 registros)
INSERT INTO movimiento (id_movimiento, tipo_movimiento, fecha_movimiento, observacion, id_empleado) VALUES
    (1, 'ENTRADA', '2025-12-12 09:15:00', 'Abastecimiento cierre de año Central', 2),
    (2, 'ENTRADA', '2026-01-18 10:30:00', 'Ingreso bebidas Almacén Norte', 3),
    (3, 'SALIDA', '2026-02-14 14:20:00', 'Despacho pedido febrero Central', 1),
    (4, 'ENTRADA', '2026-03-22 08:45:00', 'Ingreso abarrotes Almacén Sur', 5),
    (5, 'SALIDA', '2026-04-16 16:00:00', 'Despacho limpieza Almacén Central', 2),
    (6, 'ENTRADA', '2026-05-19 11:10:00', 'Reposición atún y arroz Norte', 4),
    (7, 'SALIDA', '2026-06-25 15:30:00', 'Despacho a Hotel Plaza Real', 6),
    (8, 'ENTRADA', '2026-07-21 09:50:00', 'Ingreso aceites y azúcar Central', 2),
    (9, 'ENTRADA', '2026-08-31 08:30:00', 'Recepción bebidas fin de agosto Central', 2),
    (10, 'SALIDA', '2026-09-08 13:15:00', 'Despacho a Supermercado La Estrella', 1),
    (11, 'ENTRADA', '2026-09-24 10:00:00', 'Ingreso mensual Almacén Norte', 3),
    (12, 'SALIDA', '2026-10-05 15:40:00', 'Despacho a Minimarket El Sol', 4),
    (13, 'ENTRADA', '2026-10-18 09:20:00', 'Reposición café y aceites Sur', 5),
    (14, 'AJUSTE', '2026-10-29 17:05:00', 'Ajuste inventario por conteo Central', 1),
    (15, 'SALIDA', '2026-11-04 11:45:00', 'Despacho a Comercializadora Norte', 4),
    (16, 'ENTRADA', '2026-11-12 08:55:00', 'Ingreso desinfectantes Central y Norte', 2),
    (17, 'SALIDA', '2026-11-21 14:10:00', 'Despacho semanal Sur', 6),
    (18, 'AJUSTE', '2026-11-27 16:30:00', 'Ajuste por merma controlada en cloro', 1);

-- DETALLE_MOVIMIENTO (28 registros)
INSERT INTO detalle_movimiento (id_movimiento, id_ubicacion, id_lote, cantidad, valor_unitario, impuesto_pct) VALUES
    (1, 1, 1, 140, 0.45, 13.00),
    (1, 4, 7, 80, 1.05, 13.00),
    (2, 5, 11, 90, 0.55, 13.00),
    (3, 1, 1, 35, 0.75, 13.00),
    (4, 8, 12, 40, 1.45, 13.00),
    (4, 10, 15, 50, 0.92, 13.00),
    (5, 3, 5, 25, 4.50, 13.00),
    (6, 6, 7, 45, 1.05, 13.00),
    (6, 6, 9, 40, 1.15, 13.00),
    (7, 8, 12, 8, 2.25, 13.00),
    (8, 4, 8, 45, 2.15, 13.00),
    (8, 4, 15, 65, 0.92, 13.00),
    (9, 1, 2, 60, 0.45, 13.00),
    (9, 2, 3, 30, 1.25, 13.00),
    (10, 1, 1, 30, 0.75, 13.00),
    (10, 4, 7, 15, 1.60, 13.00),
    (11, 5, 1, 60, 0.48, 13.00),
    (11, 7, 16, 28, 1.85, 13.00),
    (12, 5, 11, 20, 0.90, 13.00),
    (12, 6, 7, 35, 1.60, 13.00),
    (13, 8, 10, 12, 2.85, 13.00),
    (13, 9, 8, 15, 2.15, 13.00),
    (14, 3, 5, 10, 3.10, 0.00),
    (15, 6, 9, 15, 1.75, 13.00),
    (16, 3, 16, 16, 1.85, 13.00),
    (17, 8, 10, 8, 4.20, 13.00),
    (17, 9, 8, 8, 3.20, 13.00),
    (18, 3, 6, 4, 0.85, 0.00);

-- AUDITORIA_INVENTARIO (3 registros)
INSERT INTO auditoria_inventario (id_auditoria, fecha_auditoria, tipo, estado, observacion, id_almacen, id_empleado_auditor) VALUES
    (1, '2026-10-28 11:00:00', 'CICLICA', 'CERRADA', 'Conteo cíclico pasillo A y B Central', 1, 1),
    (2, '2026-11-20 09:30:00', 'GENERAL', 'EN_PROCESO', 'Revisión general Almacén Norte', 2, 3),
    (3, '2026-11-28 15:00:00', 'ALEATORIA', 'ABIERTA', 'Verificación de lotes próximos a vencer Sur', 3, 5);

-- AUDITORIA_INVENTARIO_DETALLE (6 registros)
INSERT INTO auditoria_inventario_detalle (id_auditoria, id_ubicacion, id_lote, cantidad_sistema, cantidad_fisica) VALUES
    (1, 1, 1, 122, 120),
    (1, 3, 6, 44, 40),
    (2, 5, 11, 78, 80),
    (2, 6, 7, 10, 10),
    (3, 8, 10, 5, 4),
    (3, 9, 8, 7, 7);

-- DOCUMENTO_CONTABLE (6 registros)
INSERT INTO documento_contable (id_documento, tipo_documento, numero_documento, fecha_emision, fecha_vencimiento, monto_total, estado, id_proveedor, id_cliente, id_movimiento, id_empleado_registro) VALUES
    (1, 'FACTURA_COMPRA', 'FC-2026-0001', '2026-08-31', '2026-09-30', 72.89, 'PAGADO', 2, NULL, 9, 1),
    (2, 'FACTURA_VENTA', 'FV-2026-0001', '2026-09-08', '2026-10-08', 52.55, 'PAGADO', NULL, 1, 10, 1),
    (3, 'FACTURA_VENTA', 'FV-2026-0002', '2026-10-05', '2026-11-05', 83.62, 'PAGADO_PARCIAL', NULL, 2, 12, 3),
    (4, 'FACTURA_COMPRA', 'FC-2026-0002', '2026-10-18', '2026-11-18', 75.09, 'EMITIDO', 4, NULL, 13, 5),
    (5, 'FACTURA_VENTA', 'FV-2026-0003', '2026-11-04', '2026-12-04', 29.66, 'PAGADO_PARCIAL', NULL, 3, 15, 4),
    (6, 'FACTURA_VENTA', 'FV-2026-0004', '2026-11-21', '2026-12-21', 66.90, 'EMITIDO', NULL, 4, 17, 6);

-- PAGO (5 registros)
INSERT INTO pago (id_pago, id_documento, fecha_pago, monto, metodo_pago, referencia, id_empleado_registro) VALUES
    (1, 1, '2026-09-12', 72.89, 'TRANSFERENCIA', 'TRF-2026-9001', 1),
    (2, 2, '2026-09-15', 52.55, 'EFECTIVO', 'EFE-2026-9002', 1),
    (3, 3, '2026-10-15', 40.00, 'TARJETA', 'TAR-2026-9003', 3),
    (4, 3, '2026-10-28', 10.00, 'EFECTIVO', 'EFE-2026-9004', 3),
    (5, 5, '2026-11-14', 15.00, 'CHEQUE', 'CHQ-2026-9005', 4);

-- TRANSPORTISTA (3 registros)
INSERT INTO transportista (id_transportista, nombre, nit, telefono, activo) VALUES
    (1, 'TransLogística Express S.A.', 'NIT-300001', '555-3001', TRUE),
    (2, 'Rutas del Sur Ltda.', 'NIT-300002', '555-3002', TRUE),
    (3, 'CargoNorte S.R.L.', 'NIT-300003', '555-3003', TRUE);

-- GUIA_DESPACHO (4 registros)
INSERT INTO guia_despacho (id_guia, id_documento, id_transportista, numero_guia_seguimiento, estado_envio, bultos, peso_kg, fecha_despacho, id_empleado_preparador) VALUES
    (1, 2, 1, 'GUIA-2026-0001', 'ENTREGADO', 4, 28.500, '2026-09-09 09:00:00', 2),
    (2, 3, 3, 'GUIA-2026-0002', 'ENTREGADO', 5, 42.100, '2026-10-06 10:30:00', 4),
    (3, 5, 1, 'GUIA-2026-0003', 'EN_TRANSITO', 2, 12.400, '2026-11-05 08:15:00', 4),
    (4, 6, 2, 'GUIA-2026-0004', 'PREPARANDO', 3, 18.750, NULL, 6);

-- LOG_HISTORICO (8 registros)
INSERT INTO log_historico (id_empleado, accion, tabla_afectada, id_registro_afectado, detalle_cambio) VALUES
    (1, 'INSERT', 'almacen', '1,2,3', 'Carga inicial de almacenes y personal operativo.'),
    (2, 'MOVIMIENTO', 'movimiento', '9', 'Recepción de bebidas fin de agosto en Almacén Central.'),
    (1, 'MOVIMIENTO', 'movimiento', '10', 'Despacho de mercadería a Supermercado La Estrella.'),
    (1, 'AUDITORIA', 'auditoria_inventario', '1', 'Cierre de conteo cíclico en Almacén Central.'),
    (3, 'MOVIMIENTO', 'movimiento', '12', 'Despacho de productos a Minimarket El Sol.'),
    (4, 'MOVIMIENTO', 'movimiento', '15', 'Despacho parcial a Comercializadora Norte.'),
    (5, 'AUDITORIA', 'auditoria_inventario', '3', 'Apertura de conteo aleatorio de lotes próximos a vencer.'),
    (1, 'AJUSTE', 'movimiento', '18', 'Ajuste controlado por merma de cloro doméstico.');

-- USUARIO_SISTEMA (2 registros con hash PBKDF2-SHA256)
INSERT INTO usuario_sistema (id_usuario, username, password_hash, nombre_completo, rol, id_empleado, activo) VALUES
    (1, 'admin', 'pbkdf2_sha256$260000$a1b2c3d4e5f60718293a4b5c6d7e8f90$e7ea7d982aedfe817291faf14f05365b9afbc9cddf2ef151cbb740bd7f30907d', 'Ana Pérez (Administradora WMS)', 'ADMIN', 1, TRUE),
    (2, 'usuario', 'pbkdf2_sha256$260000$102030405060708090a0b0c0d0e0f001$f59aff1ea3d14ac692f69bcdd307fbb21f5ab946ef7a81395cfb9e38f4ac99d1', 'Luis García (Consulta WMS)', 'USUARIO', 2, TRUE);
