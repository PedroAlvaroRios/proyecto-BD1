import os

import mysql.connector


def main() -> None:
    config = {
        "host": os.getenv("DB_HOST", "localhost"),
        "port": int(os.getenv("DB_PORT", "3306")),
        "user": os.environ["DB_USER"],
        "password": os.environ["DB_PASSWORD"],
        "database": os.getenv("DB_NAME", "mini_mundo_almacen"),
    }

    with mysql.connector.connect(**config) as connection:
        with connection.cursor() as cursor:
            cursor.execute("SELECT COUNT(*) FROM producto")
            row = cursor.fetchone()
            if row is None:
                raise RuntimeError("La consulta no devolvió el total de productos.")
            print(f"Conexión correcta. Productos registrados: {row[0]}")


if __name__ == "__main__":
    main()
