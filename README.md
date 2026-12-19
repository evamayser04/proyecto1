# Proyecto 1B — Mapa de elementos

Aplicación Flutter multiplataforma para descubrir y compartir elementos con descripción, edad, fotografía y ubicación. Los elementos se guardan en Cloud Firestore; los usuarios pueden verlos como lista, cuadrícula o marcadores en OpenStreetMap. Cada persona puede modificar o eliminar únicamente sus propios elementos.

## Requisitos y ejecución

- Flutter y Dart compatibles con las versiones declaradas en `pubspec.yaml`.
- Proyecto Firebase con Authentication y Cloud Firestore.
- Acceso a Internet para Firebase y los mosaicos de OpenStreetMap.

```sh
flutter pub get
flutter run
```

Para probar la web localmente: `flutter run -d chrome`. No se usan emuladores Firebase; se trabaja con el proyecto configurado.

## Firebase Authentication

Están previstos los proveedores correo/contraseña y Google. La app pasa por `SplashView`, que consulta el perfil y muestra el onboarding si aún no se ha completado. El inicio de Google usa popup en web y Google Sign-In nativo en Android.

- Firebase project ID: `proyecto1-da500`
- Android application ID: `com.proyecto1.proyecto1`
- SHA-1 de Android registrado: `BF:0F:97:DB:AF:87:AB:02:E0:AD:50:EB:01:50:E3:26:14:28:26:8C`
- OAuth Web client ID: `87791689014-7143natia2isb2eau102h9222dc2qfvs.apps.googleusercontent.com`

La consola debe tener habilitados correo/contraseña y Google. Para Android, revisar que el SHA-1 de la firma utilizada para ejecutar la app esté registrado en Firebase. Si se cambia la configuración Android, descargar el `google-services.json` actualizado.

## Configuración Firebase y archivos locales

`firebase.json`, `firestore.rules` y `firestore.indexes.json` son configuración del proyecto y deben versionarse. Los archivos de configuración propios de las aplicaciones contienen identificadores específicos y deben mantenerse fuera del repositorio antes de entregar:

- `android/app/google-services.json`
- `ios/Runner/GoogleService-Info.plist` (si se genera)
- `lib/firebase_options.dart`

Los archivos de configuración específicos se excluyen mediante `.gitignore`; las copias locales se mantienen en el equipo de desarrollo y no deben subirse al repositorio.

## Firestore: datos y consultas

### Colecciones

- `Perfiles/{uid}`: `email`, `nombre`, `edad`, `onboardingVisto`, `posicion` (`GeoPoint`) y `fechaPosicion` (`Timestamp`).
- `Elementos/{id}`: `nombre`, `descripcion`, `edad`, `ownerUid`, `fechaCreacion` (`Timestamp`), `posicion` (`GeoPoint`), `fechaPosicion` (`Timestamp`) y `fotoBase64` (opcional).

La actividad pide al menos 20 documentos en `Elementos`. Hay que introducir elementos de prueba propios desde la app una vez publicadas las reglas. Para que se puedan probar todos los filtros, cada documento debe tener `edad`, `ownerUid` y `fechaCreacion`; para el mapa también `posicion`. Los documentos antiguos sin `ownerUid` siguen apareciendo en lecturas autenticadas, pero solo los nuevos documentos con propietario permiten editar y borrar bajo estas reglas.

### Consultas

1. Lista: dos condiciones `where` sobre `edad` (`0 ≤ edad ≤ 120`), escuchadas con `snapshots()` para reflejar cambios mientras está abierta.
2. Cuadrícula: `orderBy(edad, descending: true).limit(5)`, también con `snapshots()`.
3. Filtro por fechas: rango inclusivo sobre `fechaCreacion` y `ownerUid` de la persona autenticada; usa el índice compuesto declarado.
4. Paginación: `get()`, `limit(5)` y `startAfterDocument()` para cargar páginas puntuales sin mantener una suscripción continua.

Se usa `snapshots()` en listas visibles que deben actualizarse en directo. Se usa `get()` al pedir explícitamente otra página o los documentos necesarios para calcular cercanía, porque son lecturas puntuales.

## Crear, editar y borrar

Un elemento nuevo guarda como propietario el UID autenticado. La pantalla de detalle ofrece edición y borrado solo al propietario; el borrado requiere confirmación. Las reglas de Firestore vuelven a comprobar el UID para impedir que otra persona modifique o borre el documento, aunque intente saltarse la interfaz. Las operaciones muestran mensajes si Firebase las rechaza.

## Fotos

La cámara o la galería permiten elegir una foto. En web, `camera` muestra la webcam y solicita permiso al navegador; en Android/iOS se conserva la cámara del selector nativo y la galería sigue usando `image_picker`. Se decodifica, se redimensiona y se codifica como JPEG con `compute`; en Android/iOS el trabajo de CPU se realiza fuera del isolate de interfaz y se muestra un indicador mientras se procesa. En Flutter Web `compute` no crea el mismo isolate nativo y puede procesar en el hilo del navegador. Se guarda la cadena Base64 en Firestore y se limita a menos de 300 KB. Conviene comprimir antes de subir: Firestore limita cada documento a 1 MiB y una cadena Base64 ocupa más que los bytes originales. La imagen se muestra en la lista, cuadrícula y detalle.

Los permisos de cámara y galería requieren las descripciones de uso de iOS en `Info.plist` y el permiso de cámara Android. La galería de Android usa el selector del sistema.

## Ubicación y mapa

La app solicita ubicación al entrar en el mapa o al añadir la posición de un elemento. Si el GPS está apagado, el permiso se deniega o la lectura supera 15 segundos, muestra un aviso y conserva el mapa usable. Se guarda la coordenada como `GeoPoint` y la hora como `Timestamp`; `Perfil.fromFirestore` demuestra lectura tipada en el perfil.

El mapa dibuja un marcador para cada elemento geolocalizado; tocarlo abre el detalle. También muestra la posición propia, atribución visible de OpenStreetMap y `userAgentPackageName`.

GPS suele ofrecer buena precisión al aire libre a costa de más consumo y puede tardar en obtener señal. La ubicación por red/Wi-Fi suele responder rápido y consumir menos, aunque normalmente es menos precisa. El proveedor fusionado combina señales disponibles para equilibrar precisión, rapidez y consumo; se selecciona `LocationAccuracy.high` para priorizar precisión y se limita la espera para que la interfaz no quede bloqueada.

La lista «Cerca de mí» calcula la distancia con la fórmula de Haversine y ordena los elementos que tienen coordenadas. En Android/iOS el cálculo se ejecuta en un isolate y envía el avance a la interfaz; en web se procesa por bloques con cesiones al event loop del navegador, ya que no ofrece el mismo modelo de isolates que las plataformas nativas.

Con solo 20 documentos, ordenar la lista no necesita un isolate por rendimiento; se usa aquí para medir el cálculo y mostrar su progreso en la interfaz.

## Seguridad

Las reglas versionadas en `firestore.rules` permiten leer elementos solo con sesión iniciada, crear documentos asignados al UID actual y actualizar o borrar solo documentos cuyo propietario siga siendo el mismo. El perfil solo es accesible para el UID dueño. Las reglas e índices se desplegaron en Firebase el 15 de noviembre de 2026.

## Hosting

La app web está publicada en Firebase Hosting. Para generar y publicar una nueva versión:

```sh
flutter build web
firebase login
firebase use proyecto1-da500
firebase deploy --only hosting,firestore:rules,firestore:indexes
```

URL pública: [https://proyecto1-da500.web.app](https://proyecto1-da500.web.app).

## Pruebas de entrega

Completar esta tabla con resultados observados en un navegador y en un dispositivo Android. No marcar como correcto un caso que no se haya probado.

| Caso | Navegador | Android |
|---|---|---|
| Registro e inicio con correo y contraseña | Cuenta visible en Firebase Auth; flujo completo pendiente de verificar | Pendiente |
| Inicio y cancelación de Google | Proveedor habilitado; cancelar muestra el aviso de error | Pendiente |
| Lista, cuadrícula, filtro por fecha y página siguiente | Correcto: 20 elementos; filtro 13-15 nov.; cuadrícula y paginación comprobadas | Pendiente |
| Crear, editar y borrar propio; rechazo de otro UID | Correcto: CRUD propio; otra cuenta no ve Editar/Eliminar | Pendiente |
| Cámara, galería y foto comprimida bajo 300 KB | Chrome detecta la webcam y solicita permiso; denegarla muestra aviso. Foto de galería comprimida: 19 KB | Pendiente |
| Ubicación permitida, denegada, GPS apagado y timeout | Permitida y denegada; el mapa sigue funcionando sin ubicación. GPS apagado y timeout pendientes | Pendiente |
| Marcador abre detalle; orden «Cerca de mí» | Marcador y lista comprobados; distancias casi iguales porque los puntos están juntos | Pendiente |
| Sin conexión y recuperación al volver la red | Durante la desconexión aparece estado vacío; al reconectar vuelve a cargar la lista | Pendiente |
| Hosting publicado | Correcto: [proyecto1-da500.web.app](https://proyecto1-da500.web.app) | — |

## Entrega

Antes de entregar, cargar al menos 20 documentos adecuados para las consultas, ejecutar las pruebas reales, completar los resultados pendientes de este README y guardar capturas propias en el PDF breve. Etiquetar el commit final como `fase-1b` y subir el repositorio y PDF según las instrucciones del aula.

## Uso de IA

Se documenta en [IA.md](IA.md) la asistencia recibida durante la implementación.

## Fase 3: funciones como valores en Dart

La lista permite seleccionar un elemento y abrir su detalle. `HomeView` pasa
una función al widget `ElementoTile`, que la ejecuta al pulsar la tarjeta.

| Recurso | Dónde se utiliza | Para qué sirve |
|---|---|---|
| `typedef SeleccionarElemento` | [ElementoTile.dart](lib/Widgets/ElementoTile.dart) | Define una función que recibe un `Elemento` y no devuelve un valor. |
| Callback `onSeleccionar` | [HomeView.dart](lib/Views/HomeView.dart) y [ElementoTile.dart](lib/Widgets/ElementoTile.dart) | El padre decide qué hacer cuando el hijo recibe una pulsación. |
| Función de flecha | `HomeView.dart`, método `_tarjeta` | Pasa el elemento seleccionado al método que abre el detalle. |
| `map` | `MapView.dart`, método `_ordenarCercania` | Extrae los índices de los resultados ordenados. |
| `where` | `MapView.dart`, método `_mostrarCercanos` | Filtra los elementos que tienen ubicación. |
| `sort` | `MapView.dart`, método `_ordenarCercania` | Ordena los elementos por distancia. |
| `fold` | `MapView.dart`, método `_mostrarCercanos` | Suma las distancias para calcular su media. |
| `closure` | `MapView.dart`, `crearContador` y `_ordenarCercania` | Conserva el contador entre llamadas y genera índices para los elementos con ubicación. |

## Fase 3: API REST de meteorología

La aplicación consulta Open-Meteo para mostrar la temperatura actual
en la ubicación de cada elemento.

- `TiempoActual.dart` convierte la respuesta JSON mediante `fromJson`.
- `TiempoService.dart` realiza la petición HTTP con un timeout de 8 segundos
  y permite un reintento.
- `TiempoWidget.dart` muestra la carga, el error, la ausencia de datos
  y la temperatura.
- `ElementoDetailView.dart` muestra el tiempo cuando el elemento
  tiene ubicación.

### Ejecutar

```powershell
flutter run -d chrome --dart-define=TIEMPO_API_URL=https://api.open-meteo.com/v1/forecast
```

La URL se configura mediante `--dart-define` y se lee con
`String.fromEnvironment`.

### Comprobar el error

Ejecutar `flutter run -d chrome` sin configurar `TIEMPO_API_URL`.
Al abrir un elemento con ubicación debe aparecer
«Error al consultar el tiempo» y el botón «Reintentar».

### Comprobar el estado vacío

Se utilizó un servidor local de prueba que devuelve `{}` con HTTP 200.
La aplicación muestra «No hay datos meteorológicos» cuando falta `current`.
## Fase 3: servicios, pruebas y arquitectura

Consulta [la guia de servicios de la fase 3](docs/fase3_servicios.md) para arrancar los emuladores, ejecutar las pruebas y revisar el diagrama.

Para comprobar manualmente el resumen programado con el emulador abierto:

```powershell
.\functions\venv\Scripts\python.exe scripts/resumen_manual.py
```
