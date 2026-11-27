# Manual técnico — Sistema WMS Mini Mundo Almacén

## 1. Arquitectura

El sistema utiliza una arquitectura local separada por responsabilidades:

- `vista/`: HTML, CSS y JavaScript de la interfaz.
- `python/modelo/`: servidor HTTP y acceso a MySQL mediante MySQL Connector/Python.
- `almacen.sql`: creación del esquema base y carga inicial de productos.
- `wms_extension.sql`: ampliación logística del WMS.
- `wms_datos_demo.sql`: datos opcionales de demostración.
- `consultas.sql`: consultas operativas, reportes y consultas críticas.

El navegador no accede directamente a MySQL. El servidor escucha únicamente en `127.0.0.1`, aplica CORS/origen local y permite únicamente consultas `SELECT` registradas o reportes SQL parametrizados de lectura.

## 2. Requisitos

- Windows 10/11.
- Python 3.10 o posterior.
- MySQL 8.0.16 o posterior.
- MySQL Connector/Python, definido en `requirements.txt`.
- Navegador moderno con soporte Canvas.

## 3. Instalación

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
```

## 4. Creación de la base de datos

1. Iniciar MySQL 8.
2. Configurar `local_infile` si se usa `LOAD DATA LOCAL INFILE`.
3. Ajustar la ruta de `productos.csv` dentro de `almacen.sql` si fuera necesario.
4. Ejecutar:

```powershell
mysql --local-infile=1 -u root -p < almacen.sql
mysql -u root -p mini_mundo_almacen < wms_extension.sql
mysql -u root -p mini_mundo_almacen < wms_datos_demo.sql
```

`wms_datos_demo.sql` es opcional y puede omitir el último comando.

## 5. Ejecución

```powershell
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

El servidor muestra la URL real asignada. Se puede fijar un puerto válido:

```powershell
$env:WMS_HTTP_PORT = "8081"
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

## 6. API interna

- `GET /api/config`: devuelve valores predeterminados de conexión.
- `GET /api/status`: indica si existe una conexión MySQL activa.
- `GET /api/queries`: devuelve las pestañas del archivo `consultas.sql`.
- `POST /api/connect`: crea la conexión MySQL.
- `POST /api/queries/run`: ejecuta una consulta registrada de lectura.
- `POST /api/dashboard`: obtiene los datos de los cinco gráficos.
- `POST /api/reports`: genera reportes generales, por fechas, agrupados, detallados, históricos, top 10 y alertas.

Todas las rutas POST de modificación deben conservarse como consultas de lectura desde el navegador; la aplicación no expone edición directa ni escritura arbitraria.

## 7. Dashboard

Los cinco gráficos consultan MySQL al conectarse y cada 60 segundos:

1. Stock por almacén: distribución de existencias.
2. Entradas y salidas: movimientos por tipo.
3. Inventario por estado: disponibles, dañados, reservados y cuarentena.
4. Top 10: productos con mayor cantidad movida.
5. Movimientos mensuales: actividad de los últimos 12 meses.

Cada gráfico incluye título, leyenda, valores y porcentaje cuando corresponde.

## 8. Consultas implementadas

`consultas.sql` contiene consulta general, consulta por clave primaria, búsqueda por múltiples criterios, registros activos e inactivos, consultas de tres tablas, agregaciones, fechas, subconsultas, filtros avanzados y reportes obligatorios.

## 9. Seguridad y continuidad

- No se guarda la contraseña en el servidor ni en el navegador.
- Las variables de entorno contienen únicamente valores predeterminados.
- Realizar respaldos antes de ejecutar migraciones.
- `wms_extension.sql` está diseñada como migración de una sola vez.
- Limitar el acceso físico al puerto local es una medida adicional.

## 10. Diagnóstico

- `10013`: cambiar o quitar `WMS_HTTP_PORT`.
- `Access denied for user`: revisar usuario y contraseña.
- Base desconocida: ejecutar primero `almacen.sql`.
- Tabla inexistente: ejecutar `wms_extension.sql`.
- `LOAD DATA LOCAL INFILE`: habilitar el servidor y el cliente antes de importar.
