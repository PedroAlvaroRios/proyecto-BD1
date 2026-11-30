"""DAO administrativo con operaciones CRUD parametrizadas, SPs TCL y registro en bitácora."""

from __future__ import annotations

import re
from decimal import Decimal, InvalidOperation
from typing import Any

import mysql.connector

from .conexion import DatabaseConnectionManager

DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
UNIDADES_VALIDAS = {"UNIDAD", "CAJA", "PAQUETE", "LITRO", "KILOGRAMO"}
CALIDADES_VALIDAS = {"PENDIENTE", "APROBADO", "RECHAZADO", "VENCIDO"}
TIPOS_MOVIMIENTO = {"ENTRADA", "SALIDA", "AJUSTE"}
METODOS_PAGO = {"EFECTIVO", "TRANSFERENCIA", "TARJETA", "CHEQUE"}


def _req_str(data: dict[str, Any], key: str, label: str, max_len: int = 200) -> str:
    value = str(data.get(key, "") or "").strip()
    if not value:
        raise ValueError(f"El campo '{label}' es obligatorio.")
    if len(value) > max_len:
        raise ValueError(f"El campo '{label}' excede el máximo de {max_len} caracteres.")
    return value


def _opt_str(data: dict[str, Any], key: str, max_len: int = 255) -> str | None:
    raw = data.get(key)
    if raw is None:
        return None
    value = str(raw).strip()
    if not value:
        return None
    if len(value) > max_len:
        raise ValueError(f"El campo '{key}' excede el máximo de {max_len} caracteres.")
    return value


def _req_int(data: dict[str, Any], key: str, label: str, minimum: int = 0) -> int:
    raw = data.get(key)
    if raw is None or str(raw).strip() == "":
        raise ValueError(f"El campo '{label}' es obligatorio.")
    try:
        val = int(raw)
    except (TypeError, ValueError) as exc:
        raise ValueError(f"El campo '{label}' debe ser un número entero.") from exc
    if val < minimum:
        raise ValueError(f"El campo '{label}' debe ser mayor o igual a {minimum}.")
    return val


def _req_decimal(
    data: dict[str, Any],
    key: str,
    label: str,
    minimum: Decimal = Decimal("0"),
    strictly_positive: bool = False,
) -> Decimal:
    raw = data.get(key)
    if raw is None or str(raw).strip() == "":
        raise ValueError(f"El campo '{label}' es obligatorio.")
    try:
        val = Decimal(str(raw).strip())
    except InvalidOperation as exc:
        raise ValueError(f"El campo '{label}' debe ser un número decimal válido.") from exc
    if strictly_positive and val <= minimum:
        raise ValueError(f"El campo '{label}' debe ser mayor que {minimum}.")
    if not strictly_positive and val < minimum:
        raise ValueError(f"El campo '{label}' debe ser mayor o igual a {minimum}.")
    return val.quantize(Decimal("0.01"))


def _parse_bool(value: Any, default: bool = True) -> bool:
    if value is None or value == "":
        return default
    if isinstance(value, bool):
        return value
    text = str(value).strip().lower()
    if text in {"1", "true", "si", "sí", "on"}:
        return True
    if text in {"0", "false", "no", "off"}:
        return False
    raise ValueError("Valor booleano inválido.")


def _opt_date(data: dict[str, Any], key: str, label: str) -> str | None:
    val = _opt_str(data, key, max_len=20)
    if val is None:
        return None
    if not DATE_RE.match(val):
        raise ValueError(f"La fecha '{label}' debe tener formato AAAA-MM-DD.")
    return val


def _translate_mysql_error(exc: mysql.connector.Error) -> ValueError:
    """Convierte errores de integridad de MySQL 8 en mensajes claros en español."""
    if exc.errno == 1062:
        return ValueError(f"Ya existe un registro duplicado con ese valor único ({exc.msg}).")
    if exc.errno == 1452:
        return ValueError("La referencia seleccionada (categoría, producto, almacén o empleado) no existe.")
    if exc.errno in (3819, 1264):
        return ValueError(f"Los datos incumplen una restricción CHECK o de dominio ({exc.msg}).")
    if exc.sqlstate == "45000":
        return ValueError(exc.msg or "Operación rechazada por regla de negocio en MySQL.")
    return ValueError(f"Error MySQL ({exc.errno}): {exc.msg}")


class AdminDao:
    """Encapsula lecturas y escrituras autorizadas exclusivamente para el rol ADMIN."""

    def __init__(self, db_manager: DatabaseConnectionManager) -> None:
        self._db = db_manager

    @staticmethod
    def _log_audit(
        cursor: Any,
        admin_user: dict[str, Any],
        accion: str,
        tabla: str,
        registro_id: Any,
        detalle: str,
    ) -> None:
        cursor.execute(
            """
            INSERT INTO log_historico (
                id_empleado, accion, tabla_afectada, id_registro_afectado, detalle_cambio
            ) VALUES (%s, %s, %s, %s, %s)
            """,
            (
                admin_user.get("id_empleado"),
                accion,
                tabla,
                str(registro_id),
                f"[ADMIN:{admin_user['username']}] {detalle}",
            ),
        )

    # ------------------------------------------------------------------
    # Catálogos auxiliares para formularios y modales
    # ------------------------------------------------------------------
    def get_catalogos(self) -> dict[str, list[dict[str, Any]]]:
        return {
            "almacenes": self._db.fetch_dicts(
                "SELECT id_almacen, codigo, nombre FROM almacen WHERE activo = TRUE ORDER BY nombre"
            ),
            "categorias": self._db.fetch_dicts(
                "SELECT id_categoria, nombre FROM categoria WHERE activo = TRUE ORDER BY nombre"
            ),
            "productos": self._db.fetch_dicts(
                "SELECT id_producto, sku, nombre, precio_unitario FROM producto WHERE activo = TRUE ORDER BY nombre"
            ),
            "empleados": self._db.fetch_dicts(
                """
                SELECT e.id_empleado,
                       CONCAT(e.nombre, ' ', e.apellido) AS nombre_completo,
                       e.id_almacen,
                       a.nombre AS almacen
                FROM empleado AS e
                JOIN almacen AS a ON a.id_almacen = e.id_almacen
                WHERE e.activo = TRUE
                ORDER BY e.nombre, e.apellido
                """
            ),
            "ubicaciones": self._db.fetch_dicts(
                """
                SELECT u.id_ubicacion,
                       u.id_almacen,
                       a.nombre AS almacen,
                       u.codigo_barras,
                       CONCAT(a.codigo, ' · ', u.pasillo, '-', u.estanteria, '-', u.nivel, '-', u.bin) AS etiqueta
                FROM ubicacion AS u
                JOIN almacen AS a ON a.id_almacen = u.id_almacen
                WHERE u.activa = TRUE
                ORDER BY a.nombre, u.pasillo, u.estanteria
                """
            ),
            "lotes": self._db.fetch_dicts(
                """
                SELECT l.id_lote,
                       l.id_producto,
                       p.sku,
                       p.nombre AS producto,
                       l.numero_lote,
                       l.estado_calidad,
                       l.fecha_vencimiento
                FROM lote AS l
                JOIN producto AS p ON p.id_producto = l.id_producto
                WHERE l.activo = TRUE
                ORDER BY p.nombre, l.fecha_vencimiento
                """
            ),
            "documentos_pendientes": self._db.fetch_dicts(
                """
                SELECT id_documento,
                       tipo_documento,
                       numero_documento,
                       contraparte,
                       estado,
                       monto_total,
                       saldo_pendiente
                FROM v_estado_cuentas_documentos
                WHERE estado IN ('EMITIDO', 'PAGADO_PARCIAL')
                  AND saldo_pendiente > 0
                ORDER BY fecha_emision DESC
                """
            ),
        }

    # ------------------------------------------------------------------
    # PRODUCTOS
    # ------------------------------------------------------------------
    def list_productos(self) -> list[dict[str, Any]]:
        return self._db.fetch_dicts(
            """
            SELECT p.id_producto,
                   p.sku,
                   p.nombre,
                   p.descripcion,
                   p.precio_unitario,
                   p.unidad_medida,
                   p.id_categoria,
                   c.nombre AS categoria,
                   p.activo
            FROM producto AS p
            JOIN categoria AS c ON c.id_categoria = p.id_categoria
            ORDER BY p.id_producto ASC
            """
        )

    def create_producto(self, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        sku = _req_str(data, "sku", "SKU", 30)
        nombre = _req_str(data, "nombre", "Nombre", 120)
        descripcion = _opt_str(data, "descripcion", 255)
        precio = _req_decimal(data, "precio_unitario", "Precio unitario", Decimal("0"), strictly_positive=True)
        unidad = _req_str(data, "unidad_medida", "Unidad de medida", 20).upper()
        if unidad not in UNIDADES_VALIDAS:
            raise ValueError(f"Unidad de medida inválida. Usa: {', '.join(sorted(UNIDADES_VALIDAS))}.")
        id_categoria = _req_int(data, "id_categoria", "Categoría", minimum=1)
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        INSERT INTO producto (sku, nombre, descripcion, precio_unitario, unidad_medida, id_categoria, activo)
                        VALUES (%s, %s, %s, %s, %s, %s, %s)
                        """,
                        (sku, nombre, descripcion, precio, unidad, id_categoria, activo),
                    )
                    new_id = cur.lastrowid
                    self._log_audit(
                        cur,
                        admin_user,
                        "INSERT",
                        "producto",
                        new_id,
                        f"Producto creado: {sku} - {nombre} (precio={precio})",
                    )
            return {"id_producto": new_id, "message": f"Producto '{nombre}' creado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    def update_producto(
        self, id_producto: int, data: dict[str, Any], admin_user: dict[str, Any]
    ) -> dict[str, Any]:
        sku = _req_str(data, "sku", "SKU", 30)
        nombre = _req_str(data, "nombre", "Nombre", 120)
        descripcion = _opt_str(data, "descripcion", 255)
        precio = _req_decimal(data, "precio_unitario", "Precio unitario", Decimal("0"), strictly_positive=True)
        unidad = _req_str(data, "unidad_medida", "Unidad de medida", 20).upper()
        if unidad not in UNIDADES_VALIDAS:
            raise ValueError(f"Unidad de medida inválida. Usa: {', '.join(sorted(UNIDADES_VALIDAS))}.")
        id_categoria = _req_int(data, "id_categoria", "Categoría", minimum=1)
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        UPDATE producto
                        SET sku = %s,
                            nombre = %s,
                            descripcion = %s,
                            precio_unitario = %s,
                            unidad_medida = %s,
                            id_categoria = %s,
                            activo = %s
                        WHERE id_producto = %s
                        """,
                        (sku, nombre, descripcion, precio, unidad, id_categoria, activo, id_producto),
                    )
                    if cur.rowcount == 0:
                        cur.execute("SELECT 1 FROM producto WHERE id_producto = %s", (id_producto,))
                        if cur.fetchone() is None:
                            raise ValueError(f"No existe el producto #{id_producto}.")
                    self._log_audit(
                        cur,
                        admin_user,
                        "UPDATE",
                        "producto",
                        id_producto,
                        f"Producto actualizado: {sku} - {nombre} (precio={precio}, activo={activo})",
                    )
            return {"id_producto": id_producto, "message": f"Producto #{id_producto} actualizado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    # ------------------------------------------------------------------
    # REGLAS DE REORDEN (Clave compuesta: id_almacen, id_producto)
    # ------------------------------------------------------------------
    def list_reglas_reorden(self) -> list[dict[str, Any]]:
        return self._db.fetch_dicts(
            """
            SELECT r.id_almacen,
                   a.nombre AS almacen,
                   r.id_producto,
                   p.sku,
                   p.nombre AS producto,
                   r.stock_minimo,
                   r.punto_reorden,
                   r.stock_maximo,
                   COALESCE(inv.stock_disponible, 0) AS stock_disponible,
                   IF(COALESCE(inv.stock_disponible, 0) <= r.punto_reorden, TRUE, FALSE) AS en_alerta
            FROM regla_reorden AS r
            JOIN almacen AS a ON a.id_almacen = r.id_almacen
            JOIN producto AS p ON p.id_producto = r.id_producto
            LEFT JOIN (
                SELECT u.id_almacen,
                       l.id_producto,
                       SUM(i.cantidad_existente) AS stock_disponible
                FROM inventario AS i
                JOIN ubicacion AS u ON u.id_ubicacion = i.id_ubicacion
                JOIN lote AS l ON l.id_lote = i.id_lote
                JOIN estado_stock AS es ON es.id_estado = i.id_estado
                WHERE es.permite_venta = TRUE
                GROUP BY u.id_almacen, l.id_producto
            ) AS inv ON inv.id_almacen = r.id_almacen AND inv.id_producto = r.id_producto
            ORDER BY a.nombre, p.nombre
            """
        )

    def create_regla_reorden(self, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        id_almacen = _req_int(data, "id_almacen", "Almacén", minimum=1)
        id_producto = _req_int(data, "id_producto", "Producto", minimum=1)
        stock_min = _req_int(data, "stock_minimo", "Stock mínimo", minimum=0)
        punto_reorden = _req_int(data, "punto_reorden", "Punto de reorden", minimum=0)
        stock_max = _req_int(data, "stock_maximo", "Stock máximo", minimum=0)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        INSERT INTO regla_reorden (id_almacen, id_producto, stock_minimo, punto_reorden, stock_maximo)
                        VALUES (%s, %s, %s, %s, %s)
                        """,
                        (id_almacen, id_producto, stock_min, punto_reorden, stock_max),
                    )
                    self._log_audit(
                        cur,
                        admin_user,
                        "INSERT",
                        "regla_reorden",
                        f"{id_almacen}:{id_producto}",
                        f"Regla creada (min={stock_min}, reorden={punto_reorden}, max={stock_max})",
                    )
            return {"message": "Regla de reorden creada correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    def update_regla_reorden(
        self, id_almacen: int, id_producto: int, data: dict[str, Any], admin_user: dict[str, Any]
    ) -> dict[str, Any]:
        stock_min = _req_int(data, "stock_minimo", "Stock mínimo", minimum=0)
        punto_reorden = _req_int(data, "punto_reorden", "Punto de reorden", minimum=0)
        stock_max = _req_int(data, "stock_maximo", "Stock máximo", minimum=0)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        UPDATE regla_reorden
                        SET stock_minimo = %s,
                            punto_reorden = %s,
                            stock_maximo = %s
                        WHERE id_almacen = %s AND id_producto = %s
                        """,
                        (stock_min, punto_reorden, stock_max, id_almacen, id_producto),
                    )
                    if cur.rowcount == 0:
                        cur.execute(
                            "SELECT 1 FROM regla_reorden WHERE id_almacen = %s AND id_producto = %s",
                            (id_almacen, id_producto),
                        )
                        if cur.fetchone() is None:
                            raise ValueError("No existe la regla de reorden seleccionada.")
                    self._log_audit(
                        cur,
                        admin_user,
                        "UPDATE",
                        "regla_reorden",
                        f"{id_almacen}:{id_producto}",
                        f"Regla actualizada (min={stock_min}, reorden={punto_reorden}, max={stock_max})",
                    )
            return {"message": "Regla de reorden actualizada correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    # ------------------------------------------------------------------
    # LOTES
    # ------------------------------------------------------------------
    def list_lotes(self) -> list[dict[str, Any]]:
        return self._db.fetch_dicts(
            """
            SELECT l.id_lote,
                   l.id_producto,
                   p.sku,
                   p.nombre AS producto,
                   l.numero_lote,
                   l.fecha_fabricacion,
                   l.fecha_vencimiento,
                   l.estado_calidad,
                   l.activo
            FROM lote AS l
            JOIN producto AS p ON p.id_producto = l.id_producto
            ORDER BY l.id_lote DESC
            """
        )

    def create_lote(self, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        id_producto = _req_int(data, "id_producto", "Producto", minimum=1)
        numero_lote = _req_str(data, "numero_lote", "Número de lote", 80)
        fecha_fab = _opt_date(data, "fecha_fabricacion", "Fecha fabricación")
        fecha_ven = _opt_date(data, "fecha_vencimiento", "Fecha vencimiento")
        estado_calidad = _req_str(data, "estado_calidad", "Estado de calidad", 20).upper()
        if estado_calidad not in CALIDADES_VALIDAS:
            raise ValueError(f"Estado de calidad inválido. Usa: {', '.join(sorted(CALIDADES_VALIDAS))}.")
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        INSERT INTO lote (
                            id_producto, numero_lote, fecha_fabricacion, fecha_vencimiento, estado_calidad, activo
                        ) VALUES (%s, %s, %s, %s, %s, %s)
                        """,
                        (id_producto, numero_lote, fecha_fab, fecha_ven, estado_calidad, activo),
                    )
                    new_id = cur.lastrowid
                    self._log_audit(
                        cur,
                        admin_user,
                        "INSERT",
                        "lote",
                        new_id,
                        f"Lote creado: {numero_lote} (producto={id_producto}, calidad={estado_calidad})",
                    )
            return {"id_lote": new_id, "message": f"Lote '{numero_lote}' creado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    def update_lote(self, id_lote: int, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        numero_lote = _req_str(data, "numero_lote", "Número de lote", 80)
        fecha_fab = _opt_date(data, "fecha_fabricacion", "Fecha fabricación")
        fecha_ven = _opt_date(data, "fecha_vencimiento", "Fecha vencimiento")
        estado_calidad = _req_str(data, "estado_calidad", "Estado de calidad", 20).upper()
        if estado_calidad not in CALIDADES_VALIDAS:
            raise ValueError(f"Estado de calidad inválido. Usa: {', '.join(sorted(CALIDADES_VALIDAS))}.")
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        UPDATE lote
                        SET numero_lote = %s,
                            fecha_fabricacion = %s,
                            fecha_vencimiento = %s,
                            estado_calidad = %s,
                            activo = %s
                        WHERE id_lote = %s
                        """,
                        (numero_lote, fecha_fab, fecha_ven, estado_calidad, activo, id_lote),
                    )
                    if cur.rowcount == 0:
                        cur.execute("SELECT 1 FROM lote WHERE id_lote = %s", (id_lote,))
                        if cur.fetchone() is None:
                            raise ValueError(f"No existe el lote #{id_lote}.")
                    self._log_audit(
                        cur,
                        admin_user,
                        "UPDATE",
                        "lote",
                        id_lote,
                        f"Lote actualizado: {numero_lote} (venc={fecha_ven}, calidad={estado_calidad})",
                    )
            return {"id_lote": id_lote, "message": f"Lote #{id_lote} actualizado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    # ------------------------------------------------------------------
    # PROVEEDORES
    # ------------------------------------------------------------------
    def list_proveedores(self) -> list[dict[str, Any]]:
        return self._db.fetch_dicts(
            "SELECT id_proveedor, nombre, nit, telefono, correo, direccion, activo FROM proveedor ORDER BY id_proveedor"
        )

    def create_proveedor(self, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        nombre = _req_str(data, "nombre", "Nombre", 100)
        nit = _req_str(data, "nit", "NIT", 20)
        telefono = _req_str(data, "telefono", "Teléfono", 25)
        correo = _opt_str(data, "correo", 120)
        direccion = _req_str(data, "direccion", "Dirección", 200)
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        INSERT INTO proveedor (nombre, nit, telefono, correo, direccion, activo)
                        VALUES (%s, %s, %s, %s, %s, %s)
                        """,
                        (nombre, nit, telefono, correo, direccion, activo),
                    )
                    new_id = cur.lastrowid
                    self._log_audit(cur, admin_user, "INSERT", "proveedor", new_id, f"Proveedor creado: {nombre} ({nit})")
            return {"id_proveedor": new_id, "message": f"Proveedor '{nombre}' creado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    def update_proveedor(
        self, id_proveedor: int, data: dict[str, Any], admin_user: dict[str, Any]
    ) -> dict[str, Any]:
        nombre = _req_str(data, "nombre", "Nombre", 100)
        nit = _req_str(data, "nit", "NIT", 20)
        telefono = _req_str(data, "telefono", "Teléfono", 25)
        correo = _opt_str(data, "correo", 120)
        direccion = _req_str(data, "direccion", "Dirección", 200)
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        UPDATE proveedor
                        SET nombre = %s, nit = %s, telefono = %s, correo = %s, direccion = %s, activo = %s
                        WHERE id_proveedor = %s
                        """,
                        (nombre, nit, telefono, correo, direccion, activo, id_proveedor),
                    )
                    if cur.rowcount == 0:
                        cur.execute("SELECT 1 FROM proveedor WHERE id_proveedor = %s", (id_proveedor,))
                        if cur.fetchone() is None:
                            raise ValueError(f"No existe el proveedor #{id_proveedor}.")
                    self._log_audit(cur, admin_user, "UPDATE", "proveedor", id_proveedor, f"Proveedor actualizado: {nombre} ({nit})")
            return {"id_proveedor": id_proveedor, "message": f"Proveedor #{id_proveedor} actualizado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    # ------------------------------------------------------------------
    # CLIENTES
    # ------------------------------------------------------------------
    def list_clientes(self) -> list[dict[str, Any]]:
        return self._db.fetch_dicts(
            "SELECT id_cliente, nombre, nit, telefono, correo, direccion, activo FROM cliente ORDER BY id_cliente"
        )

    def create_cliente(self, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        nombre = _req_str(data, "nombre", "Nombre", 100)
        nit = _req_str(data, "nit", "NIT", 20)
        telefono = _opt_str(data, "telefono", 25)
        correo = _opt_str(data, "correo", 120)
        direccion = _opt_str(data, "direccion", 200)
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        INSERT INTO cliente (nombre, nit, telefono, correo, direccion, activo)
                        VALUES (%s, %s, %s, %s, %s, %s)
                        """,
                        (nombre, nit, telefono, correo, direccion, activo),
                    )
                    new_id = cur.lastrowid
                    self._log_audit(cur, admin_user, "INSERT", "cliente", new_id, f"Cliente creado: {nombre} ({nit})")
            return {"id_cliente": new_id, "message": f"Cliente '{nombre}' creado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    def update_cliente(self, id_cliente: int, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        nombre = _req_str(data, "nombre", "Nombre", 100)
        nit = _req_str(data, "nit", "NIT", 20)
        telefono = _opt_str(data, "telefono", 25)
        correo = _opt_str(data, "correo", 120)
        direccion = _opt_str(data, "direccion", 200)
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        UPDATE cliente
                        SET nombre = %s, nit = %s, telefono = %s, correo = %s, direccion = %s, activo = %s
                        WHERE id_cliente = %s
                        """,
                        (nombre, nit, telefono, correo, direccion, activo, id_cliente),
                    )
                    if cur.rowcount == 0:
                        cur.execute("SELECT 1 FROM cliente WHERE id_cliente = %s", (id_cliente,))
                        if cur.fetchone() is None:
                            raise ValueError(f"No existe el cliente #{id_cliente}.")
                    self._log_audit(cur, admin_user, "UPDATE", "cliente", id_cliente, f"Cliente actualizado: {nombre} ({nit})")
            return {"id_cliente": id_cliente, "message": f"Cliente #{id_cliente} actualizado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    # ------------------------------------------------------------------
    # TRANSPORTISTAS
    # ------------------------------------------------------------------
    def list_transportistas(self) -> list[dict[str, Any]]:
        return self._db.fetch_dicts(
            "SELECT id_transportista, nombre, nit, telefono, activo FROM transportista ORDER BY id_transportista"
        )

    def create_transportista(self, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        nombre = _req_str(data, "nombre", "Nombre", 100)
        nit = _req_str(data, "nit", "NIT", 20)
        telefono = _req_str(data, "telefono", "Teléfono", 25)
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        "INSERT INTO transportista (nombre, nit, telefono, activo) VALUES (%s, %s, %s, %s)",
                        (nombre, nit, telefono, activo),
                    )
                    new_id = cur.lastrowid
                    self._log_audit(cur, admin_user, "INSERT", "transportista", new_id, f"Transportista creado: {nombre} ({nit})")
            return {"id_transportista": new_id, "message": f"Transportista '{nombre}' creado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    def update_transportista(
        self, id_transportista: int, data: dict[str, Any], admin_user: dict[str, Any]
    ) -> dict[str, Any]:
        nombre = _req_str(data, "nombre", "Nombre", 100)
        nit = _req_str(data, "nit", "NIT", 20)
        telefono = _req_str(data, "telefono", "Teléfono", 25)
        activo = _parse_bool(data.get("activo"), True)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        UPDATE transportista
                        SET nombre = %s, nit = %s, telefono = %s, activo = %s
                        WHERE id_transportista = %s
                        """,
                        (nombre, nit, telefono, activo, id_transportista),
                    )
                    if cur.rowcount == 0:
                        cur.execute("SELECT 1 FROM transportista WHERE id_transportista = %s", (id_transportista,))
                        if cur.fetchone() is None:
                            raise ValueError(f"No existe el transportista #{id_transportista}.")
                    self._log_audit(cur, admin_user, "UPDATE", "transportista", id_transportista, f"Transportista actualizado: {nombre} ({nit})")
            return {"id_transportista": id_transportista, "message": f"Transportista #{id_transportista} actualizado correctamente."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    # ------------------------------------------------------------------
    # OPERACIONES TRANSACCIONALES VÍA PROCEDIMIENTOS ALMACENADOS (TCL)
    # ------------------------------------------------------------------
    def registrar_movimiento(self, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        tipo = _req_str(data, "tipo_movimiento", "Tipo de movimiento", 20).upper()
        if tipo not in TIPOS_MOVIMIENTO:
            raise ValueError(f"Tipo inválido. Usa: {', '.join(sorted(TIPOS_MOVIMIENTO))}.")
        id_empleado = _req_int(data, "id_empleado", "Empleado responsable", minimum=1)
        id_ubicacion = _req_int(data, "id_ubicacion", "Ubicación", minimum=1)
        id_lote = _req_int(data, "id_lote", "Lote", minimum=1)
        cantidad = _req_int(data, "cantidad", "Cantidad", minimum=1)
        valor_unitario = _req_decimal(data, "valor_unitario", "Valor unitario", Decimal("0"), strictly_positive=False)
        impuesto_pct = _req_decimal(data, "impuesto_pct", "Impuesto %", Decimal("0"), strictly_positive=False)
        if impuesto_pct > Decimal("100"):
            raise ValueError("El porcentaje de impuesto no puede superar 100.")
        observacion = _opt_str(data, "observacion", 255) or f"Registrado desde panel web por {admin_user['username']}"

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    result_args = cur.callproc(
                        "sp_registrar_movimiento_simple",
                        (tipo, id_empleado, id_ubicacion, id_lote, cantidad, valor_unitario, impuesto_pct, observacion, 0),
                    )
                    while cur.nextset():
                        pass
                    new_mov_id = int(result_args[8])
                with conn.cursor() as log_cur:
                    self._log_audit(
                        log_cur,
                        admin_user,
                        "MOVIMIENTO",
                        "movimiento",
                        new_mov_id,
                        f"SP sp_registrar_movimiento_simple ({tipo}, ubic={id_ubicacion}, lote={id_lote}, cant={cantidad})",
                    )
            return {
                "id_movimiento": new_mov_id,
                "message": f"Movimiento #{new_mov_id} ({tipo}) registrado con éxito.",
            }
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc

    def registrar_pago(self, data: dict[str, Any], admin_user: dict[str, Any]) -> dict[str, Any]:
        id_documento = _req_int(data, "id_documento", "Documento contable", minimum=1)
        fecha_pago = _opt_date(data, "fecha_pago", "Fecha de pago")
        if fecha_pago is None:
            raise ValueError("El campo 'Fecha de pago' es obligatorio.")
        monto = _req_decimal(data, "monto", "Monto", Decimal("0"), strictly_positive=True)
        metodo_pago = _req_str(data, "metodo_pago", "Método de pago", 30).upper()
        if metodo_pago not in METODOS_PAGO:
            raise ValueError(f"Método de pago inválido. Usa: {', '.join(sorted(METODOS_PAGO))}.")
        referencia = _opt_str(data, "referencia", 100)
        id_empleado = _req_int(data, "id_empleado", "Empleado que registra", minimum=1)

        try:
            with self._db.transaction() as conn:
                with conn.cursor() as cur:
                    cur.callproc(
                        "sp_registrar_pago_documento",
                        (id_documento, fecha_pago, monto, metodo_pago, referencia, id_empleado),
                    )
                    while cur.nextset():
                        pass
                with conn.cursor() as log_cur:
                    self._log_audit(
                        log_cur,
                        admin_user,
                        "INSERT",
                        "pago",
                        id_documento,
                        f"SP sp_registrar_pago_documento (doc={id_documento}, monto={monto}, metodo={metodo_pago})",
                    )
            return {"message": f"Pago de {monto} registrado correctamente sobre el documento #{id_documento}."}
        except mysql.connector.Error as exc:
            raise _translate_mysql_error(exc) from exc
