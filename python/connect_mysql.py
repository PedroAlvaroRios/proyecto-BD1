"""Script de verificación de conexión a MySQL utilizando la capa DAO."""

from __future__ import annotations

import sys
from pathlib import Path

PYTHON_DIR = Path(__file__).resolve().parent
if str(PYTHON_DIR) not in sys.path:
    sys.path.insert(0, str(PYTHON_DIR))

from config import load_db_config
from dao import DatabaseConnectionManager, WmsDao


def main() -> None:
    config = load_db_config(require_credentials=True)
    db_manager = DatabaseConnectionManager()
    db_manager.connect(config)
    try:
        dao = WmsDao(db_manager)
        total_productos = dao.get_product_count()
        print(f"Conexión correcta a '{config.database}'. Productos registrados: {total_productos}")
    finally:
        db_manager.close()


if __name__ == "__main__":
    main()
