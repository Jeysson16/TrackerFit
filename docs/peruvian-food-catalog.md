# Catálogo peruano de alimentos

La aplicación incluye 1.081 entradas con energía, proteínas, carbohidratos totales y grasas de la tabla pública del Instituto Nacional de Salud del Perú.

- Fuente: https://tablasperuanas.ins.gob.pe/
- Consulta: 6 de noviembre de 2026, páginas 0 a 11 del listado público.
- Archivo incluido en el APK: `assets/data/peruvian_foods.json`.
- Base de los valores: 100 g de parte comestible, respetando el estado y la preparación indicados en el nombre del alimento.
- Se omitieron las entradas con algún macronutriente o energía sin dato disponible. Los valores negativos usados por la fuente para indicar ausencia de información no se convierten en cero.
- Se conservan el código del INS, el nombre original, el grupo y la página de procedencia. Los identificadores de catálogo llevan el prefijo `ins:` y no se presentan como códigos de barras comerciales.

La búsqueda local ignora tildes y acepta equivalencias como banana/plátano, aguacate/palta, quinoa/quinua y frejol/frijol. El catálogo funciona sin conexión. Las consultas que no coinciden con el catálogo conservan la búsqueda en las fuentes externas existentes.

Las categorías y la selección inicial favorecen alimentos habituales, sin convertir el catálogo en recomendaciones para una condición médica específica.
