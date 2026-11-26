# proyecto-BD1
proyecto univesitario de una base de datos de productos

Consulta la [guía para contribuidores](./CONTRIBUTING.md) para conocer los requisitos, las extensiones recomendadas y cómo preparar la base de datos local.

Los ejemplos para conectar a MySQL desde [Python](./python/connect_mysql.py) y [Java](./java/src/main/java/org/proyectobd1/ConnectMySql.java) están incluidos junto con sus dependencias.

El ejemplo Java abre una ventana con pestañas para las secciones de `consultas.sql`. La interfaz está en `java/src/main/java/org/proyectobd1/vista` y el acceso a datos en `java/src/main/java/org/proyectobd1/modelo`. Pide la contraseña de MySQL al iniciar si no está definida la variable `DB_PASSWORD`.

El esquema WMS se amplía con `wms_extension.sql`, que crea las entidades del diagrama y migra el inventario existente a ubicaciones físicas. Ejecútalo una sola vez después de `almacen.sql`; conserva la tabla anterior como `inventario_resumen`. `wms_datos_demo.sql` es opcional y agrega registros identificados como demostración. Luego abre la aplicación Java para revisar 14 pestañas de datos, relaciones y diccionario de columnas.