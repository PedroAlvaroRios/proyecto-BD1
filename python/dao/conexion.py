"""Gestión segura de conexiones y transacciones MySQL con mysql-connector-python."""

from __future__ import annotations

import threading
from contextlib import contextmanager
from typing import Any, Iterator

import mysql.connector

from config import DbConfig


class DatabaseConnectionManager:
    """Administra la conexión MySQL compartida con bloqueo de hilo y soporte TCL."""

    def __init__(self) -> None:
        self._lock = threading.RLock()
        self._connection: Any = None
        self._database_name: str | None = None

    @property
    def is_connected(self) -> bool:
        with self._lock:
            return self._connection is not None and bool(self._connection.is_connected())

    @property
    def database_name(self) -> str | None:
        with self._lock:
            return self._database_name

    def connect(self, config: DbConfig, timeout_seconds: int = 8) -> None:
        """Abre una nueva conexión MySQL y cierra la previa si existía."""
        new_connection = mysql.connector.connect(
            host=config.host,
            port=config.port,
            database=config.database,
            user=config.user,
            password=config.password,
            connection_timeout=timeout_seconds,
            autocommit=False,
        )
        with self._lock:
            old_connection = self._connection
            self._connection = new_connection
            self._database_name = config.database
            if old_connection is not None:
                old_connection.close()

    def close(self) -> None:
        """Cierra la conexión activa de forma segura."""
        with self._lock:
            if self._connection is not None:
                self._connection.close()
                self._connection = None
                self._database_name = None

    def require_connection(self) -> Any:
        """Devuelve la conexión activa o lanza ConnectionError si no existe."""
        with self._lock:
            if self._connection is None or not self._connection.is_connected():
                raise ConnectionError("Conecta a la base de datos antes de consultar.")
            return self._connection

    @contextmanager
    def transaction(self) -> Iterator[Any]:
        """Contexto transaccional: confirma con commit() o revierte con rollback()."""
        connection = self.require_connection()
        with self._lock:
            try:
                yield connection
                connection.commit()
            except Exception:
                connection.rollback()
                raise

    def fetch_dicts(
        self,
        sql: str,
        parameters: tuple[Any, ...] = (),
        max_rows: int = 2_000,
    ) -> list[dict[str, Any]]:
        """Ejecuta una consulta parametrizada de lectura y devuelve diccionarios."""
        connection = self.require_connection()
        with self._lock:
            with connection.cursor(dictionary=True) as cursor:
                cursor.execute(sql, parameters)
                rows = cursor.fetchmany(max_rows + 1)
                return rows[:max_rows]

    def fetch_table(
        self,
        sql: str,
        parameters: tuple[Any, ...] = (),
        max_rows: int = 2_000,
    ) -> tuple[list[str], list[tuple[Any, ...]], bool]:
        """Ejecuta una consulta parametrizada y retorna (columnas, filas, truncado)."""
        connection = self.require_connection()
        with self._lock:
            with connection.cursor() as cursor:
                cursor.execute(sql, parameters)
                columns = [column[0] for column in cursor.description or ()]
                rows = cursor.fetchmany(max_rows + 1)
                truncated = len(rows) > max_rows
                return columns, rows[:max_rows], truncated
