# Manual de Usuario — Sistema WMS Mini Mundo Almacén

## 1. Inicio del Sistema

1. Verifique que **MySQL 8** esté en ejecución y que la base `mini_mundo_almacen` haya sido cargada:
   ```powershell
   .\.venv\Scripts\python.exe .\python\init_db.py
   ```
2. Inicie el servidor web local desde PowerShell en la carpeta raíz del proyecto:
   ```powershell
   .\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
   ```
3. Abra en su navegador la dirección indicada en la terminal (por defecto `http://127.0.0.1:8080`).

> Si tenía una versión anterior del servidor ejecutándose, deténgala primero con `Ctrl+C` antes de iniciar la nueva para evitar errores de ruta o caché.

---

## 2. Iniciar Sesión y Perfiles (RBAC)

Al abrir la aplicación verá la pantalla **Iniciar sesión en el WMS**:

- **Administrador (`ADMIN`):** usuario `admin` · contraseña `admin123`
  - Barra superior muestra su nombre, el badge **Administrador** y el indicador **Modo Administrador · Lectura y escritura**.
- **Usuario (`USUARIO`):** usuario `usuario` · contraseña `usuario123`
  - Barra superior muestra su nombre, el badge **Usuario · Solo lectura** y el indicador **Modo Solo lectura · Consultas SELECT**.

Para cambiar de cuenta o finalizar su jornada, haga clic en **Cerrar sesión** en la barra superior.

---

## 3. Funcionalidades Disponibles para `USUARIO` (Solo Lectura)

1. **Dashboard estadístico:** Cinco gráficos actualizados automáticamente cada 60 segundos:
   - Stock por almacén
   - Tipo de movimientos (`ENTRADA`, `SALIDA`, `AJUSTE`)
   - Inventario por estado (`DISPONIBLE`, `DANADO`, `RESERVADO`, `CUARENTENA`)
   - Top 10 productos movidos
   - Movimientos mensuales (últimos 12 meses)
2. **Reportes del sistema:** Siete reportes paramétricos (con rango inicial `2026-08-31` a `2026-11-30`):
   - Reporte general, Filtrado por fechas, Resumido por agrupación, Detallado por producto, Histórico (`log_historico` / `bitacora`), Top 10 y Reporte de alertas.
3. **Explorador WMS (Consultas y relaciones):** Permite revisar el SQL (`Ver SQL`) y ejecutar cualquiera de las **23 consultas** de solo lectura registradas.

---

## 4. Funcionalidades Adicionales para `ADMIN` (Gestión y Edición en Vivo)

Además de todas las funciones de visualización, el Administrador accede a:

### 4.1 Mantenimiento de Tablas Maestras
En la tarjeta **Gestión y Edición (Administrador)** dispone de pestañas para:
- **Productos** (SKU, nombre, precio unitario, unidad de medida, categoría, estado activo, descripción)
- **Reglas de reorden** (`stock_minimo`, `punto_reorden`, `stock_maximo` y visualización en vivo del stock disponible y alerta)
- **Lotes** (número de lote, fechas de fabricación/vencimiento, estado de calidad)
- **Proveedores**, **Clientes** y **Transportistas**

Para operar:
- Use la barra de búsqueda para filtrar registros.
- Pulse **+ Nuevo registro** para crear un elemento.
- Pulse **Editar** en cualquier fila para abrir el formulario modal, modificar valores y guardar cambios directamente en MySQL.

### 4.2 Registrar Movimiento / Pago (Procedimientos Almacenados TCL)
En la pestaña **Registrar Movimiento / Pago**:
- **Registrar Movimiento:** Seleccione tipo (`ENTRADA`, `SALIDA`, `AJUSTE`), empleado responsable, ubicación física (del mismo almacén que el empleado), lote, cantidad, valor unitario e impuesto. El sistema actualiza automáticamente `inventario` y registra el movimiento.
- **Registrar Pago:** Seleccione un documento con saldo pendiente, fecha, monto, método de pago y empleado; el sistema valida que no exceda el saldo y actualiza el estado del documento (`PAGADO_PARCIAL` o `PAGADO`).

### 4.3 Refresco Automático y Auditoría
Al guardar cualquier creación, edición o movimiento/pago:
- El sistema registra automáticamente la operación en `log_historico` (visible en la vista `bitacora` y en el *Reporte histórico*).
- Se actualizan de inmediato sin recargar la página: la tabla de administración, las **5 gráficas del Dashboard**, el **reporte visible** y la **consulta activa del Explorador**.
- Si ocurre una violación de regla en MySQL (por ejemplo stock insuficiente, lote vencido marcado como `APROBADO` o pago superior al saldo), verá el mensaje explicativo exacto en pantalla sin alterar los datos.

---

## 5. Solución de Problemas Frecuentes

- **`Ruta API no encontrada` al iniciar sesión:** Reinicie el servidor `servidor_wms.py` (`Ctrl+C` en la terminal anterior y vuelva a ejecutarlo) y recargue la página con `Ctrl+F5`.
- **`Sin conexión` a MySQL:** Verifique que el servicio MySQL 8 esté iniciado y que `.env` tenga la contraseña correcta en `DB_PASSWORD`.
- **Puerto ocupado:** Retire `WMS_HTTP_PORT` o asígnele otro puerto libre (ej. `8081`).
