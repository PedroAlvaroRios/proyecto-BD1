# Manual de Usuario — Sistema WMS Mini Mundo Almacén

## 1. Inicio

1. Asegúrese de que el servicio de **MySQL 8** esté iniciado y la base `mini_mundo_almacen` cargada con los scripts de `sql/`.
2. Abra PowerShell en la carpeta raíz del proyecto.
3. Inicie el servidor local:

```powershell
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

4. Abra en el navegador la dirección mostrada en la terminal (por defecto `http://127.0.0.1:8080`).

## 2. Conectarse a MySQL

En la tarjeta **Conexión MySQL**:

- **Servidor:** `localhost`
- **Puerto:** `3306`
- **Base de datos:** `mini_mundo_almacen`
- **Usuario:** `root` (o `wms_web_lectura` para solo lectura)
- **Contraseña:** su clave local configurada en MySQL

Pulse **Conectar**. El indicador superior cambiará a **Conectado**.

## 3. Explorador de Consultas y Relaciones

En **Consultas y relaciones**:

1. Seleccione una pestaña (ej. *Catálogo y proveedores (N:M)*, *Picking FEFO*, *Alerta de stock crítico*, *Movimientos y detalle*, *Documentos y estado de cuenta*).
2. Despliegue **Ver SQL** si desea inspeccionar la sentencia normalizada.
3. Pulse **Ejecutar consulta** para visualizar la tabla de resultados.

## 4. Dashboard Estadístico

Al conectarse, el panel muestra cinco gráficos actualizados automáticamente cada 60 segundos:

- **Stock por almacén**
- **Tipo de movimientos** (`ENTRADA`, `SALIDA`, `AJUSTE`)
- **Inventario por estado** (`DISPONIBLE`, `DANADO`, `RESERVADO`, `CUARENTENA`)
- **Top 10 productos movidos**
- **Movimientos mensuales** (últimos 12 meses)

## 5. Reportes del Sistema

En **Reportes del sistema**:

1. Seleccione el tipo de reporte (`Reporte general`, `Por fechas`, `Resumido por agrupación`, `Detallado por producto`, `Histórico`, `Top 10`, `Alertas`).
2. Para el reporte por fechas, especifique el rango **Desde** y **Hasta**.
3. Pulse **Generar reporte**.

## 6. Interpretación Operativa

- **Alertas de reposición:** aparecen cuando el stock vendible (`permite_venta = TRUE`) por almacén y producto es menor o igual al `punto_reorden`.
- **Picking FEFO:** prioriza lotes `APROBADO` ordenados por `fecha_vencimiento` ascendente para despachar primero los productos próximos a vencer.
- **Cierre:** cierre la pestaña del navegador y presione `Ctrl+C` en la terminal.
