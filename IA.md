# Uso de herramientas de IA

Se utilizó asistencia de IA para revisar el enunciado de Fase 1b, explicar Flutter/Firebase y ayudar a desarrollar y documentar el modelo de elementos, las consultas de Firestore, el mapa, la ubicación, las fotografías y las reglas de seguridad.

La autora debe revisar el código, comprenderlo y comprobar personalmente el comportamiento en Android, navegador y Firebase antes de entregar. Las pruebas, capturas, despliegue de Hosting y configuración de Firebase se completan con la cuenta y dispositivos de la autora.

## Actividad UT02: isolates y comunicación con la red

### Uso de IA

- **Herramienta y finalidad:** ChatGPT/Codex para revisar el enunciado, proponer una API pública sin clave y ayudar a implementar el modelo JSON, las medidas de tiempo, el pool concurrente, la deduplicación de peticiones y la cola de prioridades.
- **Petición realizada:** «Actividad individual de la UT02 (isolates), sobre tu proyecto: peticiones HTTP a una API o a una Cloud Function, JSON, peticiones concurrentes, llamadas duplicadas y prioridades. Todo gratuito: la Cloud Function en el emulador de Firebase, o una API pública sin clave. Qué se entrega: el enlace a la rama o a la petición de cambios del repositorio del proyecto en el cuadro de texto, y el informe en PDF (máximo tres páginas). El repositorio lleva el fichero IA.md en la raíz.»
- **Respuesta y resultado:** se eligió JSONPlaceholder y se generaron borradores de `FotoRemota`, `RedService`, `ColaPeticiones` y `RedView`. El servicio separa el tiempo HTTP del parseo JSON, ofrece `Isolate.run`, limita las descargas a K trabajadores, registra reintentos y comparte peticiones idénticas mientras siguen en curso. La cola guarda trazas en memoria de aplicación para que la sincronización continúe al salir de la pantalla.
- **Cambios aceptados y motivo:** se añadieron esos componentes y el acceso a la pantalla desde `HomeView` para concentrar las demostraciones de UT02 en la aplicación existente. Se usan datos públicos de prueba, sin claves ni datos personales.
- **Estado de comprobación:** las medidas y trazas de Chrome están recogidas en `docs/ut02/trazas.md`. La validación nativa de `Isolate.run` sigue pendiente: Windows se interrumpió al quedarse sin espacio y el emulador Android quedó offline.
- **Pendiente/resuelto manualmente:** comprobar `Isolate.run` y la respuesta de la interfaz en un destino nativo, si se consigue iniciar; entregar el informe PDF y el enlace de la rama.

### Ampliación de pruebas UT02

- **Herramienta y finalidad:** ChatGPT/Codex, para completar el recuento repetido de llamadas duplicadas y evitar que la cola deje el trabajo de fondo sin atender.
- **Petición realizada:** «intentemoslo hacer rapidamente» y «lo que se puede hacer antes hagamoslo ya».
- **Respuesta y resultado:** se añadió una comparación de 100 rondas por modo (sin protección y compartiendo el `Future`) y una regla que atiende una tarea de fondo tras un máximo de tres tareas de usuario consecutivas.
- **Cambios aceptados y motivo:** se añadieron dos botones de demostración en `RedView`, manteniendo la estructura existente. La cola conserva prioridad de usuario y añade un límite de espera para el fondo.
- **Estado de comprobación:** análisis estático sin errores; quedan avisos informativos preexistentes. En Chrome se ejecutaron 100 rondas (200 HTTP sin protección y 100 compartidas) y la prueba de equidad (diez tareas de usuario y tres de fondo; las observadas terminaron con HTTP 200). La prueba nativa de `Isolate.run` sigue pendiente porque el emulador no se conecta.
