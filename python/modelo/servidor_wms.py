"""Servidor HTTP local del explorador WMS con autenticación, sesiones y control RBAC."""

from __future__ import annotations

import json
import os
import re
import secrets
import sys
import threading
import time
import webbrowser
from http.cookies import SimpleCookie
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
from dao import AdminDao, AuthDao, DatabaseConnectionManager, WmsDao

VISTA = ROOT / "vista"
CONSULTAS_SQL = ROOT / "sql" / "04_reportes_y_consultas.sql"
MAX_BODY_BYTES = 32_768
SESSION_COOKIE_NAME = "wms_session"
SESSION_TTL_SECONDS = 8 * 3600

_queries: list[dict[str, Any]] = []
_db_manager = DatabaseConnectionManager()
_wms_dao = WmsDao(_db_manager)
_auth_dao = AuthDao(_db_manager)
_admin_dao = AdminDao(_db_manager)

_sessions: dict[str, dict[str, Any]] = {}
_sessions_lock = threading.RLock()


def _json_bytes(payload: Any) -> bytes:
    return json.dumps(payload, ensure_ascii=False, default=str).encode("utf-8")


def _loopback_host(host_header: str | None) -> bool:
    if not host_header:
        return False
    hostname = urlparse(f"http://{host_header}").hostname
    return hostname in {"127.0.0.1", "localhost", "::1"}


def _create_session(user: dict[str, Any]) -> str:
    token = secrets.token_urlsafe(32)
    with _sessions_lock:
        _sessions[token] = {
            "user": user,
            "expires_at": time.time() + SESSION_TTL_SECONDS,
        }
    return token


def _get_session_user(token: str | None) -> dict[str, Any] | None:
    if not token:
        return None
    with _sessions_lock:
        entry = _sessions.get(token)
        if not entry:
            return None
        if entry["expires_at"] < time.time():
            _sessions.pop(token, None)
            return None
        return entry["user"]


def _delete_session(token: str | None) -> None:
    if not token:
        return
    with _sessions_lock:
        _sessions.pop(token, None)


class WmsRequestHandler(BaseHTTPRequestHandler):
    server_version = "MiniMundoWMS/3.0"

    # ------------------------------------------------------------------
    # Despacho HTTP
    # ------------------------------------------------------------------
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
        if not self._check_write_origin():
            self._send_json(403, {"error": "Origen de solicitud no permitido."})
            return

        if parsed_path == "/api/login":
            self._login()
        elif parsed_path == "/api/logout":
            self._logout()
        elif parsed_path == "/api/connect":
            self._connect()
        elif parsed_path == "/api/queries/run":
            self._run_query()
        elif parsed_path == "/api/dashboard":
            self._dashboard()
        elif parsed_path == "/api/reports":
            self._report()
        elif parsed_path.startswith("/api/admin/"):
            self._handle_admin_post(parsed_path)
        else:
            self._send_json(404, {"error": "Ruta API no encontrada."})

    def do_PUT(self) -> None:
        parsed_path = urlparse(self.path).path
        if not self._check_write_origin():
            self._send_json(403, {"error": "Origen de solicitud no permitido."})
            return

        if parsed_path.startswith("/api/admin/"):
            self._handle_admin_put(parsed_path)
        else:
            self._send_json(404, {"error": "Ruta API no encontrada."})

    def do_PATCH(self) -> None:
        self._reject_disallowed_method()

    def do_DELETE(self) -> None:
        self._reject_disallowed_method()

    def _reject_disallowed_method(self) -> None:
        if not self._check_write_origin():
            self._send_json(403, {"error": "Origen de solicitud no permitido."})
            return
        user = self._require_user()
        if user is None:
            return
        if user["rol"] != "ADMIN":
            self._send_json(403, {"error": "Acceso denegado: requiere rol Administrador."})
            return
        self._send_json(405, {"error": "Método HTTP no habilitado para esta ruta."})

    def log_message(self, format: str, *args: Any) -> None:
        # Nunca registrar cuerpos de formularios ni credenciales.
        super().log_message(format, *args)

    # ------------------------------------------------------------------
    # Autenticación y RBAC
    # ------------------------------------------------------------------
    def _extract_token(self) -> str | None:
        auth_header = self.headers.get("Authorization", "")
        if auth_header.lower().startswith("bearer "):
            token = auth_header[7:].strip()
            if token:
                return token

        cookie_header = self.headers.get("Cookie", "")
        if cookie_header:
            jar = SimpleCookie()
            jar.load(cookie_header)
            morsel = jar.get(SESSION_COOKIE_NAME)
            if morsel and morsel.value:
                return morsel.value
        return None

    def _require_user(self) -> dict[str, Any] | None:
        user = _get_session_user(self._extract_token())
        if user is None:
            self._send_json(401, {"error": "Debes iniciar sesión para continuar."})
            return None
        return user

    def _require_admin(self) -> dict[str, Any] | None:
        user = self._require_user()
        if user is None:
            return None
        if user.get("rol") != "ADMIN":
            self._send_json(
                403,
                {"error": "Acceso denegado: esta operación requiere rol ADMIN."},
            )
            return None
        return user

    def _ensure_db_connected(self) -> None:
        if _db_manager.is_connected:
            return
        defaults = load_db_config(require_credentials=False)
        if defaults.password:
            _db_manager.connect(defaults)

    def _login(self) -> None:
        try:
            payload = self._read_payload()
            username = self._required(payload, "username")
            password = str(payload.get("password", ""))
            if not password:
                raise ValueError("El campo password es obligatorio.")

            self._ensure_db_connected()
            user = _auth_dao.authenticate(username, password)
            if user is None:
                self._send_json(401, {"error": "Usuario o contraseña incorrectos, o cuenta inactiva."})
                return

            token = _create_session(user)
            cookie_val = (
                f"{SESSION_COOKIE_NAME}={token}; HttpOnly; SameSite=Lax; Path=/; "
                f"Max-Age={SESSION_TTL_SECONDS}"
            )
            self._send_json(
                200,
                {"authenticated": True, "user": user, "token": token},
                extra_headers=[("Set-Cookie", cookie_val)],
            )
        except ConnectionError as exception:
            self._send_json(409, {"error": str(exception)})
        except (ValueError, mysql.connector.Error) as exception:
            self._send_json(400, {"error": str(exception)})

    def _logout(self) -> None:
        _delete_session(self._extract_token())
        clear_cookie = f"{SESSION_COOKIE_NAME}=; HttpOnly; SameSite=Lax; Path=/; Max-Age=0"
        self._send_json(
            200,
            {"authenticated": False},
            extra_headers=[("Set-Cookie", clear_cookie)],
        )

    # ------------------------------------------------------------------
    # GET API
    # ------------------------------------------------------------------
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
        elif path == "/api/me":
            user = self._require_user()
            if user is None:
                return
            self._send_json(200, {"authenticated": True, "user": user})
        elif path == "/api/queries":
            if self._require_user() is None:
                return
            self._send_json(
                200,
                [
                    {"index": item["index"], "title": item["title"], "sql": item["sql"]}
                    for item in _queries
                ],
            )
        elif path.startswith("/api/admin/"):
            self._handle_admin_get(path)
        else:
            self._send_json(404, {"error": "Ruta API no encontrada."})

    def _handle_admin_get(self, path: str) -> None:
        if self._require_admin() is None:
            return
        try:
            routes: dict[str, Any] = {
                "/api/admin/catalogos": _admin_dao.get_catalogos,
                "/api/admin/productos": _admin_dao.list_productos,
                "/api/admin/reglas-reorden": _admin_dao.list_reglas_reorden,
                "/api/admin/lotes": _admin_dao.list_lotes,
                "/api/admin/proveedores": _admin_dao.list_proveedores,
                "/api/admin/clientes": _admin_dao.list_clientes,
                "/api/admin/transportistas": _admin_dao.list_transportistas,
            }
            handler = routes.get(path)
            if handler is None:
                self._send_json(404, {"error": "Recurso administrativo no encontrado."})
                return
            data = handler()
            self._send_json(200, {"rows": data} if isinstance(data, list) else data)
        except ConnectionError as exception:
            self._send_json(409, {"error": str(exception)})
        except (ValueError, mysql.connector.Error) as exception:
            self._send_json(400, {"error": str(exception)})

    # ------------------------------------------------------------------
    # POST / PUT Admin
    # ------------------------------------------------------------------
    def _handle_admin_post(self, path: str) -> None:
        admin_user = self._require_admin()
        if admin_user is None:
            return
        try:
            payload = self._read_payload()
            routes: dict[str, Any] = {
                "/api/admin/productos": _admin_dao.create_producto,
                "/api/admin/reglas-reorden": _admin_dao.create_regla_reorden,
                "/api/admin/lotes": _admin_dao.create_lote,
                "/api/admin/proveedores": _admin_dao.create_proveedor,
                "/api/admin/clientes": _admin_dao.create_cliente,
                "/api/admin/transportistas": _admin_dao.create_transportista,
                "/api/admin/movimientos": _admin_dao.registrar_movimiento,
                "/api/admin/pagos": _admin_dao.registrar_pago,
            }
            handler = routes.get(path)
            if handler is None:
                self._send_json(404, {"error": "Operación administrativa no encontrada."})
                return
            result = handler(payload, admin_user)
            self._send_json(200, result)
        except ConnectionError as exception:
            self._send_json(409, {"error": str(exception)})
        except ValueError as exception:
            self._send_json(400, {"error": str(exception)})
        except mysql.connector.Error as exception:
            self._send_json(400, {"error": f"MySQL: {exception}"})

    def _handle_admin_put(self, path: str) -> None:
        admin_user = self._require_admin()
        if admin_user is None:
            return
        try:
            payload = self._read_payload()

            reorden_match = re.fullmatch(
                r"/api/admin/reglas-reorden/(\d+)(?:/|-)(\d+)", path
            )
            if reorden_match:
                id_almacen = int(reorden_match.group(1))
                id_producto = int(reorden_match.group(2))
                result = _admin_dao.update_regla_reorden(
                    id_almacen, id_producto, payload, admin_user
                )
                self._send_json(200, result)
                return

            single_match = re.fullmatch(
                r"/api/admin/(productos|lotes|proveedores|clientes|transportistas)/(\d+)",
                path,
            )
            if single_match:
                entity = single_match.group(1)
                record_id = int(single_match.group(2))
                handlers = {
                    "productos": _admin_dao.update_producto,
                    "lotes": _admin_dao.update_lote,
                    "proveedores": _admin_dao.update_proveedor,
                    "clientes": _admin_dao.update_cliente,
                    "transportistas": _admin_dao.update_transportista,
                }
                result = handlers[entity](record_id, payload, admin_user)
                self._send_json(200, result)
                return

            self._send_json(404, {"error": "Recurso de actualización no encontrado."})
        except ConnectionError as exception:
            self._send_json(409, {"error": str(exception)})
        except ValueError as exception:
            self._send_json(400, {"error": str(exception)})
        except mysql.connector.Error as exception:
            self._send_json(400, {"error": f"MySQL: {exception}"})

    # ------------------------------------------------------------------
    # Rutas operativas de lectura (requieren sesión iniciada)
    # ------------------------------------------------------------------
    def _connect(self) -> None:
        current_user = _get_session_user(self._extract_token())
        if _db_manager.is_connected and (current_user is None or current_user.get("rol") != "ADMIN"):
            if current_user is None:
                self._send_json(401, {"error": "Debes iniciar sesión como Administrador para reconfigurar MySQL."})
            else:
                self._send_json(403, {"error": "Solo un Administrador puede cambiar la conexión MySQL."})
            return

        try:
            form = self._read_payload()
            defaults = load_db_config(require_credentials=False)
            host = self._required(form, "host")
            port_text = self._required(form, "port")
            database = self._required(form, "database")
            username = self._required(form, "username")
            password = str(form.get("password", "")) or defaults.password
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
        if self._require_user() is None:
            return
        try:
            form = self._read_payload()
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
        if self._require_user() is None:
            return
        try:
            self._read_payload(allow_empty=True)
            charts = _wms_dao.get_dashboard_charts()
            self._send_json(200, charts)
        except ConnectionError as exception:
            self._send_json(409, {"error": str(exception)})
        except (ValueError, mysql.connector.Error) as exception:
            self._send_json(400, {"error": str(exception)})

    def _report(self) -> None:
        if self._require_user() is None:
            return
        try:
            form = self._read_payload()
            report_type = self._required(form, "report")
            from_date = str(form.get("from", "") or "").strip()
            to_date = str(form.get("to", "") or "").strip()
            rows = _wms_dao.get_report(report_type, from_date, to_date)
            self._send_json(200, {"title": report_type, "rows": rows})
        except ConnectionError as exception:
            self._send_json(409, {"error": str(exception)})
        except (ValueError, mysql.connector.Error) as exception:
            self._send_json(400, {"error": str(exception)})

    # ------------------------------------------------------------------
    # Archivos estáticos y helpers HTTP
    # ------------------------------------------------------------------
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

    def _read_payload(self, allow_empty: bool = False) -> dict[str, Any]:
        content_length_raw = self.headers.get("Content-Length", "0")
        if not content_length_raw.isdecimal():
            raise ValueError("Content-Length inválido.")
        content_length = int(content_length_raw)
        if content_length > MAX_BODY_BYTES:
            raise ValueError("La solicitud excede el tamaño permitido.")
        if content_length == 0:
            if allow_empty:
                return {}
            return {}

        raw_body = self.rfile.read(content_length).decode("utf-8")
        self._body_read = True
        content_type = self.headers.get("Content-Type", "").lower()
        if content_type.startswith("application/json"):
            parsed = json.loads(raw_body)
            if not isinstance(parsed, dict):
                raise ValueError("Se esperaba un objeto JSON.")
            return parsed
        if content_type.startswith("application/x-www-form-urlencoded"):
            return {
                key: values[-1]
                for key, values in parse_qs(raw_body, keep_blank_values=True).items()
            }
        raise ValueError("Content-Type no soportado (usa JSON o formulario URL-encoded).")

    @staticmethod
    def _required(payload: dict[str, Any], name: str) -> str:
        value = str(payload.get(name, "") or "").strip()
        if not value:
            raise ValueError(f"El campo {name} es obligatorio.")
        return value

    def _check_write_origin(self) -> bool:
        host = self.headers.get("Host")
        if not _loopback_host(host):
            return False
        origin = self.headers.get("Origin")
        if origin:
            return origin == f"http://{host}"
        # Permite clientes CLI con Bearer token cuando no hay cabecera Origin de navegador
        auth = self.headers.get("Authorization", "")
        return auth.lower().startswith("bearer ")

    def _drain_unread_body(self) -> None:
        if getattr(self, "_body_read", False):
            return
        content_length_raw = self.headers.get("Content-Length", "0")
        if content_length_raw.isdecimal():
            length = int(content_length_raw)
            if 0 < length <= MAX_BODY_BYTES:
                self.rfile.read(length)
        self._body_read = True

    def _send_json(
        self,
        status: int,
        payload: Any,
        extra_headers: list[tuple[str, str]] | None = None,
    ) -> None:
        self._drain_unread_body()
        content = _json_bytes(payload)
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self._send_security_headers()
        if extra_headers:
            for name, value in extra_headers:
                self.send_header(name, value)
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
            print(f"Aviso: no se pudo auto-conectar con .env ({exception}).")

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
