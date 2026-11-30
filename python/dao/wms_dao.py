"""Capa de Acceso a Datos (DAO) alineada al esquema normalizado mini_mundo_almacen."""

from __future__ import annotations

import re
from pathlib import Path
from typing import Any

from .conexion import DatabaseConnectionManager

MAX_ROWS = 2_000
READ_ONLY_QUERY = re.compile(r"(?is)^(?:SELECT|WITH)\b")
UNSAFE_KEYWORDS = re.compile(
    r"(?is)\b(INSERT|UPDATE|DELETE|REPLACE|TRUNCATE|DROP|ALTER|CREATE|GRANT|REVOKE|CALL|"
    r"INTO\s+(?:OUTFILE|DUMPFILE)|FOR\s+UPDATE|LOCK\s+IN\s+SHARE\s+MODE)\b"
)
COMMENT_LINE = re.compile(r"(?m)^\s*--.*$")
DATE_PATTERN = re.compile(r"^\d{4}-\d{2}-\d{2}$")


class WmsDao:
    """Encapsula todas las consultas SQL parametrizadas de lectura y reportes del WMS."""

    def __init__(self, db_manager: DatabaseConnectionManager) -> None:
        self._db = db_manager

    @staticmethod
    def split_statements(sql: str) -> list[str]:
        """Divide un bloque SQL en sentencias individuales respetando comillas."""
        statements: list[str] = []
        current: list[str] = []
        quote: str | None = None
        escaped = False

        for character in sql:
            if quote:
                current.append(character)
                if character == quote and not escaped:
                    quote = None
                escaped = character == "\\" and not escaped
                continue

            if character in ("'", '"', "`"):
                quote = character
                current.append(character)
            elif character == ";":
                statement = COMMENT_LINE.sub("", "".join(current)).strip()
                if statement:
                    statements.append(statement)
                current.clear()
            else:
                current.append(character)

        statement = COMMENT_LINE.sub("", "".join(current)).strip()
        if statement:
            statements.append(statement)
        return statements

    @classmethod
    def validate_readonly_statement(cls, statement: str) -> None:
        """Verifica que la sentencia sea estrictamente SELECT o CTE WITH de solo lectura."""
        cleaned = statement.lstrip()
        if not READ_ONLY_QUERY.match(cleaned) or UNSAFE_KEYWORDS.search(cleaned):
            raise ValueError("Solo se permiten consultas SELECT o WITH de solo lectura.")

    @classmethod
    def load_tab_queries(cls, sql_file: Path) -> list[dict[str, Any]]:
        """Carga secciones -- @tab: desde el archivo SQL de reportes."""
        queries: list[dict[str, Any]] = []
        title: str | None = None
        lines: list[str] = []

        for line in sql_file.read_text(encoding="utf-8-sig").splitlines():
            if line.startswith("-- @tab:"):
                if title is not None:
                    cls._append_query(queries, title, lines)
                title = line.removeprefix("-- @tab:").strip()
                lines = []
            elif title is not None:
                lines.append(line)

        if title is not None:
            cls._append_query(queries, title, lines)
        if not queries:
            raise RuntimeError(f"{sql_file.name} no contiene secciones -- @tab:.")
        return queries

    @classmethod
    def _append_query(cls, queries: list[dict[str, Any]], title: str, lines: list[str]) -> None:
        sql = "\n".join(lines).strip()
        statements = cls.split_statements(sql)
        if not statements:
            return
        for statement in statements:
            cls.validate_readonly_statement(statement)
        queries.append(
            {"index": len(queries), "title": title, "sql": sql, "statements": statements}
        )

    def get_product_count(self) -> int:
        """Obtiene el total de productos registrados."""
        rows = self._db.fetch_dicts("SELECT COUNT(*) AS total FROM producto")
        if not rows:
            raise RuntimeError("La consulta no devolvió el total de productos.")
        return int(rows[0]["total"])

    def execute_query_tab(self, statements: list[str]) -> list[dict[str, Any]]:
        """Ejecuta de forma segura las sentencias de una pestaña registrada."""
        results: list[dict[str, Any]] = []
        for statement in statements:
            self.validate_readonly_statement(statement)
            columns, rows, truncated = self._db.fetch_table(statement, max_rows=MAX_ROWS)
            results.append(
                {
                    "title": f"Resultado {len(results) + 1}",
                    "columns": columns,
                    "rows": rows,
                    "truncated": truncated,
                }
            )
        return results

    def get_dashboard_charts(self) -> dict[str, list[dict[str, Any]]]:
        """Consulta las 5 series estadísticas del dashboard usando el esquema normalizado."""
        return {
            "warehouses": self._db.fetch_dicts(
                """
                SELECT a.nombre AS label,
                       COALESCE(SUM(i.cantidad_existente), 0) AS value
                FROM almacen AS a
                LEFT JOIN ubicacion AS u ON u.id_almacen = a.id_almacen
                LEFT JOIN inventario AS i ON i.id_ubicacion = u.id_ubicacion
                GROUP BY a.id_almacen, a.nombre
                ORDER BY value DESC, a.nombre
                """
            ),
            "movements": self._db.fetch_dicts(
                """
                SELECT tipo_movimiento AS label,
                       COUNT(*) AS value
                FROM movimiento
                GROUP BY tipo_movimiento
                ORDER BY tipo_movimiento
                """
            ),
            "states": self._db.fetch_dicts(
                """
                SELECT es.nombre AS label,
                       COALESCE(SUM(i.cantidad_existente), 0) AS value
                FROM estado_stock AS es
                LEFT JOIN inventario AS i ON i.id_estado = es.id_estado
                GROUP BY es.id_estado, es.nombre
                ORDER BY es.id_estado
                """
            ),
            "top_products": self._db.fetch_dicts(
                """
                SELECT p.nombre AS label,
                       SUM(dm.cantidad) AS value
                FROM detalle_movimiento AS dm
                JOIN lote AS l ON l.id_lote = dm.id_lote
                JOIN producto AS p ON p.id_producto = l.id_producto
                GROUP BY p.id_producto, p.nombre
                ORDER BY value DESC, p.nombre
                LIMIT 10
                """
            ),
            "monthly": self._db.fetch_dicts(
                """
                SELECT DATE_FORMAT(fecha_movimiento, '%Y-%m') AS label,
                       COUNT(*) AS value
                FROM movimiento
                WHERE fecha_movimiento >= DATE_SUB(CURDATE(), INTERVAL 12 MONTH)
                GROUP BY DATE_FORMAT(fecha_movimiento, '%Y-%m')
                ORDER BY label
                """
            ),
        }

    def get_report(
        self, report_type: str, from_date: str = "", to_date: str = ""
    ) -> list[dict[str, Any]]:
        """Ejecuta un reporte parametrizado validando fechas y esquema normalizado."""
        if from_date and not DATE_PATTERN.match(from_date):
            raise ValueError("La fecha inicial no tiene el formato AAAA-MM-DD.")
        if to_date and not DATE_PATTERN.match(to_date):
            raise ValueError("La fecha final no tiene el formato AAAA-MM-DD.")
        if from_date and to_date and from_date > to_date:
            raise ValueError("La fecha inicial no puede ser posterior a la final.")

        start_ts = f"{from_date or '1900-01-01'} 00:00:00"
        end_ts = f"{to_date or '2999-12-31'} 23:59:59"

        report_queries: dict[str, tuple[str, tuple[Any, ...]]] = {
            "general": (
                """
                SELECT 'Almacenes' AS entidad, COUNT(*) AS cantidad FROM almacen
                UNION ALL SELECT 'Productos', COUNT(*) FROM producto
                UNION ALL SELECT 'Relaciones Producto-Proveedor', COUNT(*) FROM producto_proveedor
                UNION ALL SELECT 'Movimientos', COUNT(*) FROM movimiento
                UNION ALL SELECT 'Documentos contables', COUNT(*) FROM documento_contable
                UNION ALL SELECT 'Auditorías', COUNT(*) FROM auditoria_inventario
                """,
                (),
            ),
            "dates": (
                """
                SELECT m.id_movimiento,
                       m.fecha_movimiento,
                       m.tipo_movimiento,
                       a.nombre AS almacen,
                       CONCAT(e.nombre, ' ', e.apellido) AS responsable,
                       SUM(dm.cantidad) AS cantidad_total
                FROM movimiento AS m
                JOIN empleado AS e ON e.id_empleado = m.id_empleado
                JOIN almacen AS a ON a.id_almacen = e.id_almacen
                JOIN detalle_movimiento AS dm ON dm.id_movimiento = m.id_movimiento
                WHERE m.fecha_movimiento BETWEEN %s AND %s
                GROUP BY m.id_movimiento, m.fecha_movimiento, m.tipo_movimiento, a.nombre, e.nombre, e.apellido
                ORDER BY m.fecha_movimiento DESC, m.id_movimiento DESC
                """,
                (start_ts, end_ts),
            ),
            "grouped": (
                """
                SELECT a.nombre AS almacen,
                       COUNT(DISTINCT l.id_producto) AS productos_distintos,
                       COALESCE(SUM(i.cantidad_existente), 0) AS stock_total
                FROM almacen AS a
                LEFT JOIN ubicacion AS u ON u.id_almacen = a.id_almacen
                LEFT JOIN inventario AS i ON i.id_ubicacion = u.id_ubicacion
                LEFT JOIN lote AS l ON l.id_lote = i.id_lote
                GROUP BY a.id_almacen, a.nombre
                ORDER BY stock_total DESC
                """,
                (),
            ),
            "detailed": (
                """
                SELECT sku,
                       producto,
                       categoria,
                       almacen,
                       codigo_barras,
                       numero_lote,
                       estado_stock,
                       cantidad_existente,
                       valor_inventario
                FROM v_inventario_detallado
                ORDER BY producto, almacen, codigo_barras
                """,
                (),
            ),
            "historical": (
                """
                SELECT lh.fecha_hora,
                       lh.accion,
                       lh.tabla_afectada,
                       lh.id_registro_afectado,
                       COALESCE(CONCAT(e.nombre, ' ', e.apellido), 'SISTEMA / TRIGGER') AS usuario,
                       lh.detalle_cambio
                FROM log_historico AS lh
                LEFT JOIN empleado AS e ON e.id_empleado = lh.id_empleado
                ORDER BY lh.fecha_hora DESC, lh.id_log DESC
                LIMIT 500
                """,
                (),
            ),
            "top10": (
                """
                SELECT p.sku,
                       p.nombre AS producto,
                       COUNT(DISTINCT dm.id_movimiento) AS numero_movimientos,
                       SUM(dm.cantidad) AS unidades_movidas
                FROM producto AS p
                JOIN lote AS l ON l.id_producto = p.id_producto
                JOIN detalle_movimiento AS dm ON dm.id_lote = l.id_lote
                GROUP BY p.id_producto, p.sku, p.nombre
                ORDER BY numero_movimientos DESC, unidades_movidas DESC
                LIMIT 10
                """,
                (),
            ),
            "alerts": (
                """
                SELECT almacen,
                       sku,
                       producto,
                       stock_minimo,
                       punto_reorden,
                       stock_disponible AS stock_actual,
                       deficit_reorden AS cantidad_alerta
                FROM v_alertas_reorden
                ORDER BY cantidad_alerta DESC, almacen, producto
                """,
                (),
            ),
        }

        if report_type not in report_queries:
            raise ValueError("Tipo de reporte no válido.")

        sql, parameters = report_queries[report_type]
        return self._db.fetch_dicts(sql, parameters, max_rows=MAX_ROWS)
