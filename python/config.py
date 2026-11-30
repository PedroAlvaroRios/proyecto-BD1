"""Carga centralizada de configuración desde variables de entorno y archivo .env."""

from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
DEFAULT_ENV_FILE = ROOT_DIR / ".env"


@dataclass(frozen=True)
class DbConfig:
    """Parámetros de conexión a MySQL."""

    host: str
    port: int
    database: str
    user: str
    password: str


def load_dotenv(env_path: Path = DEFAULT_ENV_FILE) -> None:
    """Carga pares CLAVE=VALOR desde .env si existe, sin sobrescribir el entorno."""
    if not env_path.is_file():
        return
    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip().strip('"').strip("'")
        if key and key not in os.environ:
            os.environ[key] = value


def load_db_config(require_credentials: bool = False) -> DbConfig:
    """Construye DbConfig validando puerto y credenciales opcionalmente."""
    load_dotenv()
    host = os.getenv("DB_HOST", "localhost").strip() or "localhost"
    port_text = os.getenv("DB_PORT", "3306").strip() or "3306"
    if not port_text.isdecimal() or not 1 <= int(port_text) <= 65_535:
        raise ValueError("DB_PORT debe ser un entero entre 1 y 65535.")

    database = os.getenv("DB_NAME", "mini_mundo_almacen").strip() or "mini_mundo_almacen"
    user = os.getenv("DB_USER", "root" if not require_credentials else "").strip()
    password = os.getenv("DB_PASSWORD", "")

    if require_credentials and not user:
        raise RuntimeError(
            "Define DB_USER y DB_PASSWORD en las variables de entorno o en el archivo .env."
        )

    return DbConfig(
        host=host,
        port=int(port_text),
        database=database,
        user=user,
        password=password,
    )
