# Uso de herramientas de IA

Se utilizó asistencia de IA para revisar el enunciado de Fase 1b, explicar Flutter/Firebase y ayudar a desarrollar y documentar el modelo de elementos, las consultas de Firestore, el mapa, la ubicación, las fotografías y las reglas de seguridad.

La autora debe revisar el código, comprenderlo y comprobar personalmente el comportamiento en Android, navegador y Firebase antes de entregar. Las pruebas, capturas, despliegue de Hosting y configuración de Firebase se completan con la cuenta y dispositivos de la autora.

## Actividad UT02: isolates y comunicación con la red

### Uso de IA

- **Herramienta y finalidad:** ChatGPT/Codex para revisar el enunciado, proponer una API pública sin clave y ayudar a implementar el modelo JSON, las medidas de tiempo, el pool concurrente, la deduplicación de peticiones y la cola de prioridades.
- **Petición realizada:** «Actividad individual de la UT02 (isolates), sobre tu proyecto: peticiones HTTP a una API o a una Cloud Function, JSON, peticiones concurrentes, llamadas duplicadas y prioridades. Todo gratuito: la Cloud Function en el emulador de Firebase, o una API pública sin clave. Qué se entrega: el enlace a la rama o a la petición de cambios del repositorio del proyecto en el cuadro de texto, y el informe en PDF (máximo tres páginas). El repositorio lleva el fichero IA.md en la raíz.»
- **Respuesta y resultado:** se eligió JSONPlaceholder y se generaron borradores de `FotoRemota`, `RedService`, `ColaPeticiones` y `RedView`. El servicio separa el tiempo HTTP del parseo JSON, ofrece `Isolate.run`, limita las descargas a K trabajadores, registra reintentos y comparte peticiones idénticas mientras siguen en curso. La cola guarda trazas en memoria de aplicación para que la sincronización continúe al salir de la pantalla.
- **Cambios aceptados y motivo:** se añadieron esos componentes y el acceso a la pantalla desde `HomeView` para concentrar las demostraciones de UT02 en la aplicación existente. Se usan datos públicos de prueba, sin claves ni datos personales.
- **Estado de comprobación:** pendiente de ejecutar y recoger medidas reales. La compilación de Windows se interrumpió por falta de espacio en C:, así que los tiempos y trazas no se consideran resultados hasta que la autora los ejecute y los archive en `docs/ut02/trazas.md`.
- **Pendiente/resuelto manualmente:** ejecutar las demostraciones, guardar sus trazas y medidas reales, completar el informe de hasta tres páginas y crear los commits/push de UT02 desde Android Studio.
