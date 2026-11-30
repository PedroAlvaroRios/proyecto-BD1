"""DAO de autenticación contra la tabla normalizada usuario_sistema."""

from __future__ import annotations

from typing import Any

from security import verify_password

from .conexion import DatabaseConnectionManager


class AuthDao:
    """Gestiona la verificación de credenciales y perfiles RBAC."""

    def __init__(self, db_manager: DatabaseConnectionManager) -> None:
        self._db = db_manager

    def authenticate(self, username: str, password: str) -> dict[str, Any] | None:
        """Valida usuario y contraseña PBKDF2; devuelve datos de sesión sin hash."""
        clean_user = username.strip()
        if not clean_user or not password:
            return None

        rows = self._db.fetch_dicts(
            """
            SELECT id_usuario,
                   username,
                   password_hash,
                   nombre_completo,
                   rol,
                   id_empleado,
                   activo
            FROM usuario_sistema
            WHERE username = %s
            LIMIT 1
            """,
            (clean_user,),
            max_rows=1,
        )
        if not rows:
            return None

        record = rows[0]
        if not bool(record["activo"]):
            return None
        if not verify_password(password, str(record["password_hash"])):
            return None

        return {
            "id_usuario": int(record["id_usuario"]),
            "username": str(record["username"]),
            "nombre_completo": str(record["nombre_completo"]),
            "rol": str(record["rol"]),
            "id_empleado": int(record["id_empleado"]) if record["id_empleado"] is not None else None,
        }
