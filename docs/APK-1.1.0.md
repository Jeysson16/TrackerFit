# TrackerFit 1.1.0 (compilación 2)

APK personal para instalación directa en Android 8.0 o superior.

## Configuración

- Firebase Authentication y Cloud Firestore del proyecto `activities-schedules`.
- Gemini usa la clave de `.env` y el modelo `gemini-3.1-flash-lite`, probado con solicitudes reales. `GEMINI_MODEL` permite cambiarlo en una compilación posterior.
- El archivo `.env` está incluido como recurso de Flutter. No se copia su contenido a esta documentación.
- Reglas e índices de Firestore publicados desde este repositorio.
- Permisos de Internet y estado de conexión incluidos en el manifiesto de producción.
- Firma local de desarrollo conservada para instalación directa. La publicación en una tienda requiere una firma de distribución propia.

## Funciones incluidas

- Cálculo de calorías y macronutrientes, con validación de valores y consistencia energética.
- Registro de comidas por fecha y momento del día, historial y totales diarios.
- Condiciones digestivas, como gastritis, y notas de tolerancia e indicaciones profesionales guardadas con las metas.
- Sugerencias de comidas y recetas con Gemini.
- Consultor con conversación guardada: usa las metas actuales, registros de la fecha seleccionada, salud digestiva, plan activo y sesiones recientes. Las respuestas no modifican metas ni registran comidas automáticamente.
- Distribuciones y rutinas personales; selección de ejercicios para cada sesión.
- Registro de series, repeticiones, peso en kg y cumplimiento; volumen, marcas personales y avance del ciclo.
- Cola local con reintentos para sesiones, resúmenes, marcas, planes, rutinas y conversaciones. Un envío fallido conserva los datos pendientes.
- Recuperación de sesiones, rutinas e historial de entrenamiento desde Firebase.

Las consultas a Gemini, búsquedas externas y la sincronización remota necesitan conexión a Internet. Las recetas y sus macros son estimaciones.

## Compilación

```powershell
flutter pub get
flutter test --no-pub
flutter test --no-pub integration_test/release_readiness_test.dart -d emulator-5554
flutter build apk --release --build-name 1.1.0 --build-number 2
```

El APK universal se genera en `build/app/outputs/flutter-apk/app-release.apk` y la copia de entrega en `releases/TrackerFit-1.1.0.apk`.

La compilación final regenera los registrantes de plugins en modo release para excluir el complemento nativo de pruebas. Los límites de memoria y paralelismo de Gradle están ajustados en `android/gradle.properties`.

La prueba Android usa documentos temporales identificados y elimina únicamente esos documentos al terminar. No cambia las metas nutricionales ni guarda consultas de prueba en la conversación personal.

## Validación realizada

- 16 pruebas de lógica y widgets aprobadas.
- Prueba de integración en Android aprobada con Firebase real y solicitudes reales a Gemini para recetas, consultas contextuales y periodización.
- Persistencia remota comprobada para comidas, rutinas, sesiones, resúmenes, marcas y avance del plan.
- APK final instalado en Android: versión 1.1.0, compilación 2, inicio de la aplicación y conexión Firebase comprobados.
- Firma del APK, permiso de Internet y coincidencia del recurso de configuración verificados; incluye ARM de 32 y 64 bits y x86 de 64 bits.
- Análisis de los archivos de esta entrega sin incidencias. El repositorio conserva advertencias previas en otros modelos generados con Freezed.
