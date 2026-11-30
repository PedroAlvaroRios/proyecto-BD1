"""Servidor HTTP local del explorador WMS (delega consultas SQL a la capa DAO)."""

from __future__ import annotations

import json
import os
import sys
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, urlparse

import mysql.connector

ROOT = Path(__file__).resolve().parents[2]
PYTHON_DIR = ROOT / "python"
if str(PYTHON_DIR) not in sys.path:
    sys.path.insert(0, str(PYTHON_DIR))

from config import DbConfig, load_db_config
from dao import DatabaseConnectionManager, WmsDao

VISTA = ROOT / "vista"
CONSULTAS_SQL = ROOT / "sql" / "04_reportes_y_consultas.sql"
MAX_BODY_BYTES = 16_384

_queries: list[dict[str, Any]] = []
_db_manager = DatabaseConnectionManager()
_wms_dao = WmsDao(_db_manager)


def _json_bytes(payload: Any) -> bytes:
    return json.dumps(payload, ensure_ascii=False, default=str).encode("utf-8")


def _loopback_host(host_header: str | None) -> bool:
    if not host_header:
        return False
    hostname = urlparse(f"http://{host_header}").hostname
    return hostname in {"127.0.0.1", "localhost", "::1"}


class WmsRequestHandler(BaseHTTPRequestHandler):
    server_version = "MiniMundoWMS/2.0"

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
        # Nunca registrar cuerpos de formularios que puedan contener contraseñas.
        super().log_message(format, *args)

    def _handle_api_get(self, path: str) -> None:
        if path == "/api/config":
            defaults = load_db_config(require_credentials=False)
            self._send_json(
                200,
                {
                    "host": defaults.host,
                    "port": str(defaults.port),
                    "database": defaults.database,
                    "username": defaults.user,
                    "has_env_password": bool(defaults.password),
                },
            )
        elif path == "/api/status":
            self._send_json(
                200,
                {
                    "connected": _db_manager.is_connected,
                    "database": _db_manager.database_name,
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
        try:
            form = self._read_form()
            defaults = load_db_config(require_credentials=False)
            host = self._required(form, "host")
            port_text = self._required(form, "port")
            database = self._required(form, "database")
            username = self._required(form, "username")
            password = form.get("password", "") or defaults.password
            if not port_text.isdecimal() or not 1 <= int(port_text) <= 65_535:
                raise ValueError("El puerto MySQL debe estar entre 1 y 65535.")

            config = DbConfig(
                host=host,
                port=int(port_text),
                database=database,
                user=username,
                password=password,
            )
            _db_manager.connect(config)
            self._send_json(200, {"connected": True, "database": database})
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

            results = _wms_dao.execute_query_tab(_queries[index]["statements"])
            self._send_json(200, results)
        except ConnectionError as exception:
            self._send_json(409, {"error": str(exception)})
        except (ValueError, mysql.connector.Error) as exception:
            self._send_json(400, {"error": f"Consulta MySQL: {exception}"})

    def _dashboard(self) -> None:
        try:
            self._read_form()
            charts = _wms_dao.get_dashboard_charts()
            self._send_json(200, charts)
        except ConnectionError as exception:
            self._send_json(409, {"error": str(exception)})
        except (ValueError, mysql.connector.Error) as exception:
            self._send_json(400, {"error": str(exception)})

    def _report(self) -> None:
        try:
            form = self._read_form()
            report_type = self._required(form, "report")
            from_date = form.get("from", "").strip()
            to_date = form.get("to", "").strip()
            rows = _wms_dao.get_report(report_type, from_date, to_date)
            self._send_json(200, {"title": report_type, "rows": rows})
        except ConnectionError as exception:
            self._send_json(409, {"error": str(exception)})
        except (ValueError, mysql.connector.Error) as exception:
            self._send_json(400, {"error": str(exception)})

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
    defaults = load_db_config(require_credentials=False)
    _queries = _wms_dao.load_tab_queries(CONSULTAS_SQL)
    if defaults.password:
        try:
            _db_manager.connect(defaults)
            print(f"Conexión automática establecida con '{defaults.database}' desde .env.")
        except mysql.connector.Error as exception:
            print(f"Aviso: no se pudo auto-conectar con .env ({exception}). Usa el formulario web.")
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
            _db_manager.close()


if __name__ == "__main__":
    main()
