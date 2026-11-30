"""Script portable para inicializar MySQL 8 desde los scripts SQL y archivos CSV en data/."""

from __future__ import annotations

import csv
import re
import sys
from pathlib import Path
from typing import Any

import mysql.connector

ROOT_DIR = Path(__file__).resolve().parents[1]
PYTHON_DIR = ROOT_DIR / "python"
if str(PYTHON_DIR) not in sys.path:
    sys.path.insert(0, str(PYTHON_DIR))

from config import DbConfig, load_db_config

SQL_DIR = ROOT_DIR / "sql"
DATA_DIR = ROOT_DIR / "data"

# Orden estricto respetando dependencias de claves foráneas (1FN - 5FN)
CSV_LOAD_ORDER: list[tuple[str, str, list[str]]] = [
    ("almacen", "almacenes.csv", ["id_almacen", "codigo", "nombre", "direccion", "capacidad_m2", "activo"]),
    ("sector", "sectores.csv", ["id_sector", "nombre", "descripcion", "activo"]),
    ("empleado", "empleados.csv", ["id_empleado", "codigo_empleado", "nombre", "apellido", "cargo", "telefono", "correo", "id_almacen", "id_sector", "activo", "fecha_ingreso"]),
    ("categoria", "categorias.csv", ["id_categoria", "nombre", "descripcion", "activo"]),
    ("proveedor", "proveedores.csv", ["id_proveedor", "nombre", "nit", "telefono", "correo", "direccion", "activo"]),
    ("cliente", "clientes.csv", ["id_cliente", "nombre", "nit", "telefono", "correo", "direccion", "activo"]),
    ("producto", "productos.csv", ["id_producto", "sku", "nombre", "descripcion", "precio_unitario", "unidad_medida", "id_categoria", "activo"]),
    ("producto_proveedor", "producto_proveedor.csv", ["id_producto", "id_proveedor", "costo_compra", "tiempo_entrega_dias", "es_principal"]),
    ("ubicacion", "ubicaciones.csv", ["id_ubicacion", "id_almacen", "pasillo", "estanteria", "nivel", "bin", "codigo_barras", "activa"]),
    ("lote", "lotes.csv", ["id_lote", "id_producto", "numero_lote", "fecha_fabricacion", "fecha_vencimiento", "estado_calidad", "activo"]),
    ("estado_stock", "estados_stock.csv", ["id_estado", "nombre", "permite_venta", "descripcion"]),
    ("inventario", "inventario.csv", ["id_ubicacion", "id_lote", "id_estado", "cantidad_existente"]),
    ("regla_reorden", "reglas_reorden.csv", ["id_almacen", "id_producto", "stock_minimo", "punto_reorden", "stock_maximo"]),
    ("movimiento", "movimientos.csv", ["id_movimiento", "tipo_movimiento", "fecha_movimiento", "observacion", "id_empleado"]),
    ("detalle_movimiento", "detalle_movimiento.csv", ["id_movimiento", "id_ubicacion", "id_lote", "cantidad", "valor_unitario", "impuesto_pct"]),
    ("auditoria_inventario", "auditorias.csv", ["id_auditoria", "fecha_auditoria", "tipo", "estado", "observacion", "id_almacen", "id_empleado_auditor"]),
    ("auditoria_inventario_detalle", "auditoria_detalle.csv", ["id_auditoria", "id_ubicacion", "id_lote", "cantidad_sistema", "cantidad_fisica"]),
    ("documento_contable", "documentos_contables.csv", ["id_documento", "tipo_documento", "numero_documento", "fecha_emision", "fecha_vencimiento", "monto_total", "estado", "id_proveedor", "id_cliente", "id_movimiento", "id_empleado_registro"]),
    ("pago", "pagos.csv", ["id_pago", "id_documento", "fecha_pago", "monto", "metodo_pago", "referencia", "id_empleado_registro"]),
    ("transportista", "transportistas.csv", ["id_transportista", "nombre", "nit", "telefono", "activo"]),
    ("guia_despacho", "guias_despacho.csv", ["id_guia", "id_documento", "id_transportista", "numero_guia_seguimiento", "estado_envio", "bultos", "peso_kg", "fecha_despacho", "id_empleado_preparador"]),
    ("log_historico", "log_historico.csv", ["id_empleado", "accion", "tabla_afectada", "id_registro_afectado", "detalle_cambio"]),
    ("usuario_sistema", "usuarios_sistema.csv", ["id_usuario", "username", "password_hash", "nombre_completo", "rol", "id_empleado", "activo"]),
]


def parse_sql_script(sql_text: str) -> list[str]:
    """Divide un script SQL respetando directivas DELIMITER y bloques BEGIN...END."""
    statements: list[str] = []
    delimiter = ";"
    buffer: list[str] = []

    for raw_line in sql_text.splitlines():
        stripped = raw_line.strip()
        if not stripped or stripped.startswith("--"):
            continue
        delim_match = re.match(r"(?i)^DELIMITER\s+(\S+)$", stripped)
        if delim_match:
            delimiter = delim_match.group(1)
            continue

        buffer.append(raw_line)
        joined = "\n".join(buffer).rstrip()
        if joined.endswith(delimiter):
            stmt = joined[: -len(delimiter)].strip()
            if stmt:
                statements.append(stmt)
            buffer.clear()

    leftover = "\n".join(buffer).strip()
    if leftover:
        statements.append(leftover)
    return statements


def execute_sql_file(cursor: Any, sql_path: Path) -> int:
    """Ejecuta todas las sentencias de un archivo SQL."""
    text = sql_path.read_text(encoding="utf-8-sig")
    statements = parse_sql_script(text)
    for stmt in statements:
        cursor.execute(stmt)
        while cursor.nextset():
            pass
    return len(statements)


def _normalize_cell(value: str) -> Any:
    """Convierte cadenas vacías/NULL y booleanos textuales de CSV para MySQL."""
    if value == "" or value.upper() == "NULL":
        return None
    if value.upper() == "TRUE":
        return 1
    if value.upper() == "FALSE":
        return 0
    return value


def load_csv_tables(connection: Any, data_dir: Path) -> dict[str, int]:
    """Carga todos los CSV de data/ mediante INSERT parametrizado (executemany)."""
    loaded: dict[str, int] = {}
    with connection.cursor() as cursor:
        for table, filename, columns in CSV_LOAD_ORDER:
            csv_path = data_dir / filename
            if not csv_path.is_file():
                raise FileNotFoundError(f"No se encontró el archivo CSV requerido: {csv_path}")

            with csv_path.open("r", encoding="utf-8-sig", newline="") as fh:
                reader = csv.DictReader(fh)
                rows = [
                    tuple(_normalize_cell(row[col]) for col in columns)
                    for row in reader
                ]

            if rows:
                placeholders = ", ".join(["%s"] * len(columns))
                col_list = ", ".join(columns)
                sql = f"INSERT INTO {table} ({col_list}) VALUES ({placeholders})"
                cursor.executemany(sql, rows)
            loaded[table] = len(rows)
    connection.commit()
    return loaded


def verify_objects(cursor: Any, database: str) -> tuple[int, int, int, int]:
    """Cuenta tablas base, vistas, triggers y procedimientos creados."""
    cursor.execute(
        "SELECT COUNT(*) FROM information_schema.tables "
        "WHERE table_schema = %s AND table_type = 'BASE TABLE'",
        (database,),
    )
    tables = int(cursor.fetchone()[0])

    cursor.execute(
        "SELECT COUNT(*) FROM information_schema.views WHERE table_schema = %s",
        (database,),
    )
    views = int(cursor.fetchone()[0])

    cursor.execute(
        "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema = %s",
        (database,),
    )
    triggers = int(cursor.fetchone()[0])

    cursor.execute(
        "SELECT COUNT(*) FROM information_schema.routines "
        "WHERE routine_schema = %s AND routine_type = 'PROCEDURE'",
        (database,),
    )
    procedures = int(cursor.fetchone()[0])

    return tables, views, triggers, procedures


def initialize_database(config: DbConfig) -> None:
    """Ejecuta DDL, carga CSV y programabilidad (vistas, triggers, SPs, DCL)."""
    connection = mysql.connector.connect(
        host=config.host,
        port=config.port,
        user=config.user,
        password=config.password,
        connection_timeout=15,
        autocommit=False,
    )
    try:
        with connection.cursor() as cursor:
            n_ddl = execute_sql_file(cursor, SQL_DIR / "01_schema_ddl.sql")
            connection.commit()
            print(f"[1/3] DDL ejecutado: {n_ddl} sentencias.")

        loaded = load_csv_tables(connection, DATA_DIR)
        total_rows = sum(loaded.values())
        print(f"[2/3] Datos CSV cargados desde data/: {total_rows} filas en {len(loaded)} tablas.")

        with connection.cursor() as cursor:
            n_prog = execute_sql_file(cursor, SQL_DIR / "03_programabilidad_y_seguridad.sql")
            connection.commit()
            print(f"[3/3] Programabilidad y DCL ejecutados: {n_prog} sentencias.")

            tables, views, triggers, procedures = verify_objects(cursor, config.database)
            print(
                f"[OK] Base '{config.database}' lista: "
                f"{tables} tablas, {views} vistas, {triggers} triggers, {procedures} procedimientos."
            )
    except Exception:
        connection.rollback()
        raise
    finally:
        connection.close()


def main() -> None:
    config = load_db_config(require_credentials=True)
    initialize_database(config)


if __name__ == "__main__":
    main()
