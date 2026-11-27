# Manual de usuario — Sistema WMS Mini Mundo Almacén

## 1. Inicio

1. Inicie MySQL.
2. Abra PowerShell en la carpeta del proyecto.
3. Active el entorno:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
.\.venv\Scripts\Activate.ps1
```

4. Inicie la aplicación:

```powershell
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

5. Abra la dirección que aparece en la terminal.

## 2. Conectarse a MySQL

En la tarjeta **Conexión MySQL**:

- Servidor: normalmente `localhost`.
- Puerto: normalmente `3306`.
- Base de datos: `mini_mundo_almacen`.
- Usuario: por ejemplo `root`.
- Contraseña: la configurada localmente.

Pulse **Conectar**. El indicador superior cambia a **Conectado** cuando la conexión es correcta.

## 3. Consultar registros

En **Consultas y relaciones**:

1. Seleccione una pestaña.
2. Revise opcionalmente el SQL con **Ver SQL**.
3. Pulse **Ejecutar consulta**.
4. Los resultados aparecen en una tabla con encabezados y conteo de filas.

Las pestañas incluyen consultas generales e individuales, búsqueda por varios criterios, activos e inactivos, relaciones, funciones agregadas, fechas, subconsultas, ordenamientos y reportes.

## 4. Dashboard estadístico

Después de conectarse se muestran cinco gráficos:

- Stock por almacén.
- Entradas y salidas.
- Inventario por estado.
- Diez productos con mayor movimiento.
- Movimientos mensuales de los últimos 12 meses.

Los gráficos se actualizan al conectarse y cada 60 segundos. Cambiar los datos en MySQL y esperar la actualización basta para verlos reflejados.

Cada gráfico muestra título, leyenda, valores numéricos y porcentajes en los gráficos circulares.

## 5. Generar reportes

En **Reportes del sistema**:

1. Seleccione el tipo de reporte.
2. Para reportes por fechas, indique **Desde** y **Hasta**.
3. Pulse **Generar reporte**.

Tipos disponibles:

- General del sistema.
- Filtrado por fechas.
- Resumido por agrupación.
- Detallado por entidad principal.
- Histórico.
- Diez registros más relevantes.
- Alertas de reposición.

## 6. Interpretar alertas

- Una alerta de reposición aparece cuando el stock vendible llega al punto de reorden.
- Las consultas FEFO ordenan lotes vigentes por fecha de vencimiento para escoger primero los lotes que vencen antes.
- Los estados dañados, reservados o en cuarentena no se consideran disponibles para venta.

## 7. Cerrar el sistema

1. Cierre la pestaña del navegador.
2. En la terminal presione `Ctrl+C`.

## 8. Problemas frecuentes

- **Sin conexión:** confirme que MySQL está iniciado y que la contraseña es correcta.
- **Base desconocida:** ejecute primero `almacen.sql`.
- **Tablas WMS inexistentes:** ejecute `wms_extension.sql` una sola vez.
- **Puerto ocupado o bloqueado:** quite `WMS_HTTP_PORT` y reinicie para que el servidor seleccione uno disponible.
- **No aparecen datos:** ejecute `wms_datos_demo.sql` opcional o cargue datos reales.
