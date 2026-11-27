from __future__ import annotations

import json
import os
import re
import threading
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, urlparse

import mysql.connector

ROOT = Path(__file__).resolve().parents[2]
VISTA = ROOT / "vista"
CONSULTAS_SQL = ROOT / "consultas.sql"
MAX_BODY_BYTES = 16_384
MAX_ROWS = 2_000
READ_ONLY_QUERY = re.compile(r"(?is)^SELECT\b")
UNSAFE_SELECT = re.compile(
    r"(?is)\b(INTO\s+(OUTFILE|DUMPFILE)|FOR\s+UPDATE|LOCK\s+IN\s+SHARE\s+MODE)\b"
)
COMMENT_LINE = re.compile(r"(?m)^\s*--.*$")

_queries: list[dict[str, Any]] = []
_connection: Any = None
_database_name: str | None = None
_database_lock = threading.RLock()


def _split_statements(sql: str) -> list[str]:
    statements: list[str] = []
    current: list[str] = []
    quote: str | None = None
    escaped = False

    for character in sql:
        if quote:
            current.append(character)
            if character == quote and not escaped:
                quote = None
            if character == "\\" and not escaped:
                escaped = True
            else:
                escaped = False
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


def load_queries() -> list[dict[str, Any]]:
    queries: list[dict[str, Any]] = []
    title: str | None = None
    lines: list[str] = []

    for line in CONSULTAS_SQL.read_text(encoding="utf-8-sig").splitlines():
        if line.startswith("-- @tab:"):
            if title is not None:
                _append_query(queries, title, lines)
            title = line.removeprefix("-- @tab:").strip()
            lines = []
        elif title is not None:
            lines.append(line)

    if title is not None:
        _append_query(queries, title, lines)
    if not queries:
        raise RuntimeError("consultas.sql no contiene secciones -- @tab:.")
    return queries


def _append_query(queries: list[dict[str, Any]], title: str, lines: list[str]) -> None:
    sql = "\n".join(lines).strip()
    statements = _split_statements(sql)
    if not statements:
        return
    for statement in statements:
        if not READ_ONLY_QUERY.match(statement.lstrip()) or UNSAFE_SELECT.search(statement):
            raise RuntimeError(
                f'La sección "{title}" tiene una operación que no es de solo lectura.'
            )
    queries.append({"index": len(queries), "title": title, "sql": sql, "statements": statements})


def _json_bytes(payload: Any) -> bytes:
    return json.dumps(payload, ensure_ascii=False, default=str).encode("utf-8")


def _loopback_host(host_header: str | None) -> bool:
    if not host_header:
        return False
    hostname = urlparse(f"http://{host_header}").hostname
    return hostname in {"127.0.0.1", "localhost", "::1"}


class WmsRequestHandler(BaseHTTPRequestHandler):
    server_version = "MiniMundoWMS/1.0"

    def do_GET(self) -> None:
        parsed_path = urlparse(self.path).path
        if parsed_path.startswith("/api/"):
            if not _loopback_host(self.headers.get("Host")):
                self._send_json(403, {"error": "El servidor solo acepta solicitudes locales."})
                return
            self._handle_api_get(parsed_path)
            return
        self._serve_view(parsed_path)

    def do_POST(self) -> None:
        parsed_path = urlparse(self.path).path
        if not _loopback_host(self.headers.get("Host")) or not self._same_origin():
            self._send_json(403, {"error": "Origen de solicitud no permitido."})
            return
        if parsed_path == "/api/connect":
            self._connect()
        elif parsed_path == "/api/queries/run":
            self._run_query()
        elif parsed_path == "/api/dashboard":
            self._dashboard()
        elif parsed_path == "/api/reports":
            self._report()
        else:
            self._send_json(404, {"error": "Ruta API no encontrada."})

    def log_message(self, format: str, *args: Any) -> None:
        # Never log submitted form bodies, which may contain a database password.
        super().log_message(format, *args)

    def _handle_api_get(self, path: str) -> None:
        if path == "/api/config":
            self._send_json(
                200,
                {
                    "host": os.getenv("DB_HOST", "localhost"),
                    "port": os.getenv("DB_PORT", "3306"),
                    "database": os.getenv("DB_NAME", "mini_mundo_almacen"),
                    "username": os.getenv("DB_USER", "root"),
                },
            )
        elif path == "/api/status":
            with _database_lock:
                self._send_json(
                    200,
                    {
                        "connected": _connection is not None,
                        "database": _database_name,
                    },
                )
        elif path == "/api/queries":
            self._send_json(
                200,
                [
                    {"index": item["index"], "title": item["title"], "sql": item["sql"]}
                    for item in _queries
                ],
            )
        else:
            self._send_json(404, {"error": "Ruta API no encontrada."})

    def _connect(self) -> None:
        global _connection, _database_name
        try:
            form = self._read_form()
            host = self._required(form, "host")
            port_text = self._required(form, "port")
            database = self._required(form, "database")
            username = self._required(form, "username")
            password = form.get("password", "")
            if not port_text.isdecimal() or not 1 <= int(port_text) <= 65_535:
                raise ValueError("El puerto MySQL debe estar entre 1 y 65535.")

            new_connection = mysql.connector.connect(
                host=host,
                port=int(port_text),
                database=database,
                user=username,
                password=password,
                connection_timeout=8,
            )
            with _database_lock:
                old_connection = _connection
                _connection = new_connection
                _database_name = database
                if old_connection is not None:
                    old_connection.close()
            self._send_json(200, {"connected": True})
        except (ValueError, mysql.connector.Error) as exception:
            self._send_json(400, {"error": f"MySQL: {exception}"})

    def _run_query(self) -> None:
        try:
            form = self._read_form()
            index_text = self._required(form, "index")
            if not index_text.isdecimal():
                raise ValueError("El índice de consulta no es válido.")
            index = int(index_text)
            if index >= len(_queries):
                raise ValueError("La consulta seleccionada no existe.")

            with _database_lock:
                if _connection is None:
                    self._send_json(
                        409, {"error": "Conecta a la base de datos antes de consultar."}
                    )
                    return
                results = []
                with _connection.cursor() as cursor:
                    for statement in _queries[index]["statements"]:
                        if (
                            not READ_ONLY_QUERY.match(statement.lstrip())
                            or UNSAFE_SELECT.search(statement)
                        ):
                            raise ValueError("Solo se permiten consultas SELECT de lectura.")
                        cursor.execute(statement)
                        columns = [column[0] for column in cursor.description or ()]
                        rows = cursor.fetchmany(MAX_ROWS + 1)
                        truncated = len(rows) > MAX_ROWS
                        rows = rows[:MAX_ROWS]
                        results.append(
                            {
                                "title": f"Resultado {len(results) + 1}",
                                "columns": columns,
                                "rows": rows,
                                "truncated": truncated,
                            }
                        )
                self._send_json(200, results)
        except (ValueError, mysql.connector.Error) as exception:
            self._send_json(400, {"error": f"Consulta MySQL: {exception}"})

    def _require_connection(self) -> Any:
        with _database_lock:
            if _connection is None:
                raise ConnectionError("Conecta a la base de datos antes de generar reportes.")
            return _connection

    def _fetch_rows(self, sql: str, parameters: tuple[Any, ...] = ()) -> list[dict[str, Any]]:
        connection = self._require_connection()
        with _database_lock:
            with connection.cursor(dictionary=True) as cursor:
                cursor.execute(sql, parameters)
                return cursor.fetchmany(MAX_ROWS + 1)[:MAX_ROWS]

    def _dashboard(self) -> None:
        try:
            self._read_form()
            charts = {
                "warehouses": self._fetch_rows(
                    """
                    SELECT a.nombre AS label, COALESCE(SUM(i.cantidad_existente), 0) AS value
                    FROM almacen AS a
                    LEFT JOIN inventario AS i ON i.id_almacen = a.id_almacen
                    GROUP BY a.id_almacen, a.nombre
                    ORDER BY value DESC, a.nombre
                    """
                ),
                "movements": self._fetch_rows(
                    """
                    SELECT tipo_movimiento AS label, COUNT(*) AS value
                    FROM movimiento
                    GROUP BY tipo_movimiento
                    ORDER BY tipo_movimiento
                    """
                ),
                "states": self._fetch_rows(
                    """
                    SELECT e.nombre AS label,
                           COALESCE(SUM(i.cantidad_existente), 0) AS value
                    FROM estado_stock AS e
                    LEFT JOIN inventario AS i ON i.id_estado = e.id_estado
                    GROUP BY e.id_estado, e.nombre
                    ORDER BY e.id_estado
                    """
                ),
                "top_products": self._fetch_rows(
                    """
                    SELECT p.nombre AS label, SUM(d.cantidad) AS value
                    FROM detalle_movimiento AS d
                    JOIN producto AS p ON p.id_producto = d.id_producto
                    GROUP BY p.id_producto, p.nombre
                    ORDER BY value DESC, p.nombre
                    LIMIT 10
                    """
                ),
                "monthly": self._fetch_rows(
                    """
                    SELECT DATE_FORMAT(fecha, '%Y-%m') AS label,
                           COUNT(*) AS value
                    FROM movimiento
                    WHERE fecha >= DATE_SUB(CURRENT_DATE, INTERVAL 12 MONTH)
                    GROUP BY DATE_FORMAT(fecha, '%Y-%m')
                    ORDER BY label
                    """
                ),
            }
            self._send_json(200, charts)
        except (ValueError, ConnectionError, mysql.connector.Error) as exception:
            status = 409 if isinstance(exception, ConnectionError) else 400
            self._send_json(status, {"error": str(exception)})

    def _report(self) -> None:
        try:
            form = self._read_form()
            report_type = self._required(form, "report")
            from_date = form.get("from", "")
            to_date = form.get("to", "")
            date_pattern = re.compile(r"^\\d{4}-\\d{2}-\\d{2}$")

            if from_date and not date_pattern.match(from_date):
                raise ValueError("La fecha inicial no tiene el formato AAAA-MM-DD.")
            if to_date and not date_pattern.match(to_date):
                raise ValueError("La fecha final no tiene el formato AAAA-MM-DD.")
            if from_date and to_date and from_date > to_date:
                raise ValueError("La fecha inicial no puede ser posterior a la final.")

            report_sql: dict[str, tuple[str, tuple[Any, ...]]] = {
                "general": (
                    """
                    SELECT 'Almacenes' AS entidad, COUNT(*) AS cantidad FROM almacen
                    UNION ALL SELECT 'Productos', COUNT(*) FROM producto
                    UNION ALL SELECT 'Movimientos', COUNT(*) FROM movimiento
                    UNION ALL SELECT 'Documentos', COUNT(*) FROM documento_contable
                    UNION ALL SELECT 'Auditorias', COUNT(*) FROM auditoria_inventario
                    """,
                    (),
                ),
                "dates": (
                    """
                    SELECT m.id_movimiento, m.fecha, m.tipo_movimiento,
                           a.nombre AS almacen, SUM(d.cantidad) AS cantidad_total
                    FROM movimiento AS m
                    JOIN almacen AS a ON a.id_almacen = m.id_almacen
                    JOIN detalle_movimiento AS d ON d.id_movimiento = m.id_movimiento
                    WHERE m.fecha BETWEEN %s AND %s
                    GROUP BY m.id_movimiento, m.fecha, m.tipo_movimiento, a.nombre
                    ORDER BY m.fecha DESC, m.id_movimiento DESC
                    """,
                    (from_date or "1900-01-01", to_date or "2999-12-31"),
                ),
                "grouped": (
                    """
                    SELECT a.nombre AS almacen,
                           COUNT(DISTINCT i.id_producto) AS productos_distintos,
                           SUM(i.cantidad_existente) AS stock_total
                    FROM almacen AS a
                    LEFT JOIN inventario AS i ON i.id_almacen = a.id_almacen
                    GROUP BY a.id_almacen, a.nombre
                    ORDER BY stock_total DESC
                    """,
                    (),
                ),
                "detailed": (
                    """
                    SELECT p.id_producto, p.nombre AS producto,
                           c.nombre AS categoria, pr.nombre AS proveedor,
                           a.nombre AS almacen, u.codigo_barras,
                           i.cantidad_existente
                    FROM producto AS p
                    JOIN categoria AS c ON c.id_categoria = p.id_categoria
                    JOIN proveedor AS pr ON pr.id_proveedor = p.id_proveedor
                    JOIN inventario AS i ON i.id_producto = p.id_producto
                    JOIN almacen AS a ON a.id_almacen = i.id_almacen
                    JOIN ubicacion AS u ON u.id_ubicacion = i.id_ubicacion
                    ORDER BY p.nombre, a.nombre
                    """,
                    (),
                ),
                "historical": (
                    """
                    SELECT l.fecha_hora, l.accion, l.tabla_afectada,
                           l.id_registro_afectado,
                           CONCAT(e.nombre, ' ', e.apellido) AS usuario,
                           l.detalle_cambio
                    FROM log_historico AS l
                    JOIN empleado AS e ON e.id_empleado = l.id_empleado
                    ORDER BY l.fecha_hora DESC, l.id_log DESC
                    LIMIT 500
                    """,
                    (),
                ),
                "top10": (
                    """
                    SELECT p.nombre AS producto,
                           COUNT(d.id_movimiento) AS numero_movimientos,
                           SUM(d.cantidad) AS unidades_movidas
                    FROM producto AS p
                    JOIN detalle_movimiento AS d ON d.id_producto = p.id_producto
                    GROUP BY p.id_producto, p.nombre
                    ORDER BY numero_movimientos DESC, unidades_movidas DESC
                    LIMIT 10
                    """,
                    (),
                ),
                "alerts": (
                    """
                    SELECT a.nombre AS almacen, p.nombre AS producto,
                           r.punto_reorden,
                           SUM(CASE WHEN es.permite_venta THEN i.cantidad_existente ELSE 0 END)
                               AS stock_actual,
                           GREATEST(r.punto_reorden - SUM(CASE WHEN es.permite_venta
                               THEN i.cantidad_existente ELSE 0 END), 0) AS cantidad_alerta
                    FROM regla_reorden AS r
                    JOIN almacen AS a ON a.id_almacen = r.id_almacen
                    JOIN producto AS p ON p.id_producto = r.id_producto
                    LEFT JOIN inventario AS i
                      ON i.id_almacen = r.id_almacen AND i.id_producto = r.id_producto
                    LEFT JOIN estado_stock AS es ON es.id_estado = i.id_estado
                    GROUP BY a.id_almacen, a.nombre, p.id_producto, p.nombre, r.punto_reorden
                    HAVING stock_actual <= r.punto_reorden
                    ORDER BY cantidad_alerta DESC
                    """,
                    (),
                ),
            }
            if report_type not in report_sql:
                raise ValueError("Tipo de reporte no válido.")
            sql, parameters = report_sql[report_type]
            rows = self._fetch_rows(sql, parameters)
            self._send_json(200, {"title": report_type, "rows": rows})
        except (ValueError, ConnectionError, mysql.connector.Error) as exception:
            status = 409 if isinstance(exception, ConnectionError) else 400
            self._send_json(status, {"error": str(exception)})

    def _serve_view(self, path: str) -> None:
        files = {
            "/": ("index.html", "text/html; charset=utf-8"),
            "/index.html": ("index.html", "text/html; charset=utf-8"),
            "/styles.css": ("styles.css", "text/css; charset=utf-8"),
            "/app.js": ("app.js", "text/javascript; charset=utf-8"),
        }
        asset = files.get(path)
        if asset is None:
            self._send_text(404, "No encontrado.", "text/plain; charset=utf-8")
            return
        file_name, content_type = asset
        try:
            content = (VISTA / file_name).read_bytes()
        except OSError:
            self._send_text(
                500, "No se encontró un recurso de la interfaz.", "text/plain; charset=utf-8"
            )
            return
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self._send_security_headers()
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

    def _read_form(self) -> dict[str, str]:
        content_type = self.headers.get("Content-Type", "")
        if not content_type.lower().startswith("application/x-www-form-urlencoded"):
            raise ValueError("Se esperaba un formulario URL-encoded.")
        content_length = self.headers.get("Content-Length", "")
        if not content_length.isdecimal() or int(content_length) > MAX_BODY_BYTES:
            raise ValueError("El formulario excede el tamaño permitido.")
        body = self.rfile.read(int(content_length)).decode("utf-8")
        return {
            key: values[-1]
            for key, values in parse_qs(body, keep_blank_values=True).items()
        }

    @staticmethod
    def _required(form: dict[str, str], name: str) -> str:
        value = form.get(name, "").strip()
        if not value:
            raise ValueError(f"El campo {name} es obligatorio.")
        return value

    def _same_origin(self) -> bool:
        origin = self.headers.get("Origin")
        host = self.headers.get("Host")
        return bool(origin and host and origin == f"http://{host}")

    def _send_json(self, status: int, payload: Any) -> None:
        content = _json_bytes(payload)
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self._send_security_headers()
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

    def _send_text(self, status: int, text: str, content_type: str) -> None:
        content = text.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self._send_security_headers()
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

    def _send_security_headers(self) -> None:
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'self'; connect-src 'self'; style-src 'self'; script-src 'self'; "
            "img-src 'self' data:; object-src 'none'; base-uri 'none'; frame-ancestors 'none'",
        )


class LocalWmsServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def main() -> None:
    global _queries
    _queries = load_queries()
    port_text = os.getenv("WMS_HTTP_PORT", "8080")
    if not port_text.isdecimal() or not 1 <= int(port_text) <= 65_535:
        raise ValueError("WMS_HTTP_PORT debe estar entre 1 y 65535.")

    requested_port = int(port_text)
    try:
        server = LocalWmsServer(("127.0.0.1", requested_port), WmsRequestHandler)
    except OSError as exception:
        if os.getenv("WMS_HTTP_PORT") is not None:
            raise RuntimeError(
                f"No se pudo usar el puerto {requested_port} ({exception}). "
                "Prueba quitando WMS_HTTP_PORT para usar un puerto local disponible."
            ) from exception
        server = LocalWmsServer(("127.0.0.1", 0), WmsRequestHandler)
        print(
            f"No se pudo usar el puerto {requested_port}; "
            "se seleccionó automáticamente un puerto disponible."
        )

    address = f"http://127.0.0.1:{server.server_address[1]}"
    with server:
        print(f"WMS local disponible en {address}")
        try:
            webbrowser.open(address)
        except webbrowser.Error as exception:
            print(f"No se pudo abrir el navegador automáticamente: {exception}")
        print("Mantén esta terminal abierta. Presiona Ctrl+C para apagar el servidor.")
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            print("\nServidor WMS detenido.")
        finally:
            global _connection
            with _database_lock:
                if _connection is not None:
                    _connection.close()
                    _connection = None


if __name__ == "__main__":
    main()
