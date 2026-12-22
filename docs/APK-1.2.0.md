# TrackerFit 1.2.0 (compilación 3)

Cambios de nutrición:

- Catálogo local de 1.081 alimentos de las Tablas Peruanas de Composición de Alimentos del INS. Incluye frutas, tubérculos, cereales, menestras y otros alimentos comunes. Funciona sin conexión.
- Búsqueda sin tildes y con nombres equivalentes; filtros por grupo y resultados locales inmediatos.
- Selección de desayuno, almuerzo, cena o snack disponible en todos los métodos de registro.
- Escanear permite fotografiar un plato, fruta, bebida o etiqueta, o elegir una imagen de la galería. Muestra la fotografía seleccionada y permite revisar la cantidad antes de registrar.
- Controles principales de fotografía, galería y registro fijos en la parte inferior. El código de barras queda como una opción adicional.
- El cálculo de las fotos y etiquetas respeta la cantidad y unidad base; no intercambia gramos, mililitros y porciones sin información de conversión.
- Dashboard sin huecos por ausencia de registros: muestra las cuatro comidas del día, alimentos del catálogo y acciones para registrar la primera comida.
- Tarjetas de macros adaptables al texto; títulos y contenido verificados en pantallas pequeñas.

Se conserva la configuración existente de Gemini y Firebase. No cambia los datos de comidas, metas ni entrenamientos previamente guardados.

Validación: 21 pruebas de lógica y widgets aprobadas, incluida la secuencia foto → análisis → revisión → registro mediante un servicio simulado; capturas de las cuatro vistas revisadas con el renderizador de Flutter. La procedencia del catálogo se detalla en `peruvian-food-catalog.md`.

Compilación:

```powershell
flutter test --no-pub
flutter build apk --release --build-name 1.2.0 --build-number 3
```

Entrega: `releases/TrackerFit-1.2.0.apk`, para Android 8.0 o superior y firmado con la misma clave local de la versión anterior.
