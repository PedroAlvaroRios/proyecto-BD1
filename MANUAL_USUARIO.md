# Manual de Usuario — Sistema WMS Mini Mundo Almacén

## 1. Inicio

1. Asegúrese de que el servicio de **MySQL 8** esté iniciado y la base `mini_mundo_almacen` cargada (`.\.venv\Scripts\python.exe .\python\init_db.py`).
2. Abra PowerShell en la carpeta raíz del proyecto e inicie el servidor:

```powershell
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```

3. Abra en el navegador la dirección mostrada en la terminal (por defecto `http://127.0.0.1:8080`).

## 2. Iniciar Sesión y Roles (RBAC)

Al abrir el sistema se muestra la pantalla de acceso:

- **Administrador:** usuario `admin` · contraseña `admin123` (badge **Administrador** en barra superior).
- **Usuario (Solo lectura):** usuario `usuario` · contraseña `usuario123` (badge **Usuario · Solo lectura** en barra superior).

Para cambiar de perfil o terminar, pulse **Cerrar sesión** en la barra superior.

## 3. Funcionalidades para `USUARIO` (Solo lectura)

- **Dashboard estadístico:** 5 gráficos en tiempo real (Stock por almacén, Tipo de movimientos, Inventario por estado, Top 10 productos movidos, Movimientos mensuales).
- **Reportes del sistema:** 7 reportes paramétricos (rango inicial `2026-08-31` a `2026-11-30`).
- **Consultas y relaciones:** explorador de las 23 consultas SQL registradas.

## 4. Funcionalidades Adicionales para `ADMIN` (Edición en vivo)

El Administrador visualiza la sección **Gestión y Edición (Administrador)** con:

1. **Pestañas de mantenimiento:** *Productos*, *Reglas de reorden*, *Lotes*, *Proveedores*, *Clientes* y *Transportistas*.
   - Use **"+ Nuevo registro"** para crear registros o **"Editar"** en cualquier fila para modificar campos mediante el modal validado.
   - Puede editar el `punto_reorden` o `stock_minimo` en *Reglas de reorden* para comprobar en vivo cómo aparecen o desaparecen alertas en el *Reporte de alertas*.
2. **Registrar Movimiento / Pago:**
   - Ejecuta directamente los procedimientos almacenados transaccionales (`sp_registrar_movimiento_simple` y `sp_registrar_pago_documento`).
3. **Actualización automática y auditoría:**
   - Al guardar cualquier cambio, el sistema registra el evento en `log_historico` / vista `bitacora` y refresca automáticamente la tabla editada, las 5 gráficas del Dashboard, el reporte visible y la consulta activa.
