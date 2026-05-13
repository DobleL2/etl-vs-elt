# Dataset raw del workshop

Este directorio contiene reportes CSV de ventas enviados por diferentes tiendas.

- Carpeta `tiendas/`: archivos por tienda y fecha.
- Carpeta `catalog/`: catálogos de referencia (tiendas y productos).

Convencion de nombre de archivo:

`tienda_<id>_<YYYY-MM-DD>.csv`

Notas para el workshop:

- Hay variaciones de delimitador (`;` y `,`).
- Hay variaciones de nombres de columnas por tienda.
- Hay errores deliberados de calidad: fechas invalidas, nulos, duplicados, negativos, moneda no permitida, totales inconsistentes.
- Todos los archivos estan en UTF-8 para facilitar uso local en la demo.
