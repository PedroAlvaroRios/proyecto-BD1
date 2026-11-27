# proyecto-BD1
proyecto univesitario de una base de datos de productos

Consulta la [guía para contribuidores](./CONTRIBUTING.md) para conocer los requisitos, las extensiones recomendadas y cómo preparar la base de datos local.

El ejemplo para comprobar la conexión a MySQL desde [Python](./python/connect_mysql.py) está incluido.

La aplicación se ejecuta en una página web local: el frontend está en `vista` (HTML, CSS y JavaScript) y el backend en `python/modelo`. El backend Python sirve la página y se conecta a MySQL; el navegador no se conecta directamente a la base de datos. Abre la dirección que aparece en la terminal (normalmente `http://127.0.0.1:8080`); si Windows bloquea ese puerto, el servidor selecciona uno local disponible. La contraseña se ingresa en el formulario y no se conserva. El servidor solo acepta conexiones locales y ejecuta las consultas SELECT definidas.

El esquema WMS se amplía con `wms_extension.sql`, que crea las entidades del diagrama y migra el inventario existente a ubicaciones físicas. Ejecútalo una sola vez después de `almacen.sql`; conserva la tabla anterior como `inventario_resumen`. `wms_datos_demo.sql` es opcional y agrega registros identificados como demostración.

La página incluye consultas operativas obligatorias, reportes generales y filtrados, y cinco gráficos obtenidos directamente desde MySQL. Los gráficos se actualizan al conectarse y cada 60 segundos. Consulta los requisitos, instalación y operación en el [manual técnico](./MANUAL_TECNICO.md) y el [manual de usuario](./MANUAL_USUARIO.md). Para iniciar el backend:

```powershell
.\.venv\Scripts\python.exe .\python\modelo\servidor_wms.py
```