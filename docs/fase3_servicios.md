# Fase 3 · El servicio

## Arquitectura

Flutter consulta Open-Meteo por HTTPS. Firebase Emulator Suite ejecuta Auth,
Firestore y Functions en las pruebas locales. Stripe Checkout procesa pagos de
prueba y FCM envía avisos al dispositivo registrado. FCM usa el servicio real
de Firebase. El servidor WebSocket está escrito en Dart.

- `salud` responde con `{"estado":"ok"}`.
- `registrar_elemento` se dispara al crear un elemento y escribe en `Auditoria`.
- `resumen_diario` cuenta elementos y escribe `Resumenes/actual` cada día.
  El emulador puede omitir el disparador si Pub/Sub está apagado.
- `incrementar` lee y escribe el contador en una transacción. Firestore puede
  reintentar si otro cliente modifica el documento. La variante sin transacción
  espera entre lectura y escritura para mostrar actualizaciones perdidas.
- `crear_checkout` verifica la sesión y crea un pago de prueba de 5 EUR.
  `stripe_webhook` valida la firma y el modo de prueba antes de escribir
  `PagosPrueba` y `Avisos` en una transacción. El ID del evento evita duplicados.
- `enviar_aviso` lee el perfil y envía el mensaje al dispositivo del usuario.
  Guarda el ID devuelto o deja `pendiente_consola` si no puede enviarlo.
  Flutter actualiza el token y abre `PagoConfirmadoView` al tocar el aviso.

Una función como servicio (FaaS) ejecuta código al recibir un evento y la
infraestructura administra sus instancias. Flutter llama a `crear_checkout`,
Stripe llama al webhook, Firestore inicia los disparadores y el planificador
inicia el resumen. AWS Lambda también ejecuta funciones por eventos y requiere
configurar fuentes y permisos. Supabase Edge Functions ejecuta TypeScript/Deno
en su infraestructura y se integra con Supabase. Se eligió Firebase por su
integración con Auth y Firestore.

Firestore facilita leer un contador o un pago por ID y actualizar documentos
con transacciones. Las consultas entre relaciones pueden requerir duplicar datos
e índices. Una base relacional ofrece relaciones y restricciones declarativas.
El servidor verifica el pago porque el cliente puede enviar datos falsos y
varias peticiones pueden coincidir.

## Modelos de comunicación

```mermaid
flowchart LR
  App[Flutter] -->|HTTPS: petición-respuesta| API[Open-Meteo]
  App -->|Callable: petición-respuesta| Fn[Firebase Functions]
  App <-->|Canal bidireccional| WS[Servidor Dart]
  DB[(Firestore)] -->|Disparador| Fn
  Fn -->|Push dirigido| FCM[Firebase Cloud Messaging]
  FCM -->|Notificación| App
  Stripe[Stripe] -->|Webhook firmado| Fn
  Fn --> DB
```

La petición-respuesta sirve para consultar datos o iniciar un pago. Push avisa
al usuario en segundo plano. WebSocket mantiene un canal en ambos sentidos.
El disparador reacciona a un cambio en Firestore.

## Arranque local

Instala Flutter, Python con `functions/requirements.txt`, Firebase CLI y Stripe
CLI. Configura Firebase para `proyecto1-da500`. Los archivos de configuración de
la app se mantienen locales. En `functions/.secret.local` configura
`STRIPE_SECRET_KEY` con una clave de prueba y `STRIPE_WEBHOOK_SECRET` con el
secreto de `stripe listen`. Nunca añadas estos valores al repositorio.

Desde la raíz, en terminales separadas:

```powershell
firebase.cmd emulators:start --only functions,firestore,auth --project proyecto1-da500
```

```powershell
stripe listen --events checkout.session.completed,payment_intent.succeeded --forward-to http://127.0.0.1:5001/proyecto1-da500/us-central1/stripe_webhook
```

```powershell
flutter run -d emulator-5554 --dart-define=USAR_EMULADORES=true --dart-define=TIEMPO_API_URL=https://api.open-meteo.com/v1/forecast
```

Si cambia el secreto del listener, actualiza el archivo local y reinicia
Functions. El emulador sin exportación pierde sus datos al detenerse. Registra
un usuario de prueba y crea un elemento si la lista está vacía. La interfaz
local está en http://127.0.0.1:4000/ .

Para activar PaymentSheet en Android, añade al comando Flutter
`--dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_...` con la clave publicable
de prueba de la misma cuenta Stripe. El servidor crea un PaymentIntent y
espera el evento firmado `payment_intent.succeeded`. Sin esa configuración,
Android abre Checkout alojado. En web se utiliza Checkout alojado.
Las claves secretas permanecen en `functions/.secret.local`.

Para FCM web, configura la clave pública VAPID en Firebase. Ejecuta
`flutter run -d web-server --web-port=8088 --dart-define=USAR_EMULADORES=true --dart-define="FCM_VAPID_KEY=$vapid"`
con `$vapid` definido en PowerShell. Abre `http://localhost:8088` en Chrome
normal, ya que el dispositivo de depuración Chrome desactiva las notificaciones.
Pulsa el icono de
notificaciones de la barra y acepta el permiso del navegador. La aplicación
guarda el token en el perfil. El trabajador de servicio está en
`web/fcm/firebase-messaging-sw.js`. Las claves públicas deben corresponder al
mismo proyecto. El envío requiere FCM real y un navegador compatible.
Para probar la entrega, copia el `fcmToken` actual del perfil y añádelo a
Enviar mensaje de prueba en Firebase Console. Si el token cambia, vuelve a
añadirlo antes de pulsar Probar. La recepción se verificó en Chrome.

## Pruebas

Con Firebase abierto, ejecuta las comprobaciones HTTP y la comparación de 50
peticiones:

```powershell
python scripts/comprobar_servicios.py
python scripts/prueba_concurrencia.py
```

El script sincroniza el inicio de 50 trabajadores para cada función. Compara
el incremento final con las respuestas correctas y cuenta las peticiones
fallidas por separado. Los contadores son documentos de prueba locales.

La ejecución directa con Firebase CLI puede superar los recursos del equipo.
Para repetir la prueba con un servidor local de hilos y las mismas funciones,
mantén Firestore Emulator abierto. En una terminal ejecuta

```powershell
.\functions\venv\Scripts\python.exe scripts/servidor_pruebas_local.py
```

En otra terminal ejecuta

```powershell
$env:FUNCTIONS_TEST_BASE='http://127.0.0.1:5011/proyecto1-da500/us-central1'
.\functions\venv\Scripts\python.exe scripts/prueba_concurrencia.py
Remove-Item Env:FUNCTIONS_TEST_BASE
```

Al terminar, detén el servidor con Ctrl+C.

El resultado medido está en `docs/fase3_concurrencia_local.txt`.
Un bloqueo por proceso reduce la contención entre hilos y Firestore mantiene
la transacción entre instancias. Los resultados sin transacción dependen del
orden de ejecución.

## Funciones como valores

`SeleccionarElemento` en `lib/Widgets/ElementoTile.dart` define el tipo del
callback recibido del padre. `onTap` captura el elemento seleccionado.
`lib/Views/MapView.dart` usa `sort` y `map` para ordenar y transformar
distancias, y define `crearContador`, un cierre que conserva su estado.
`lib/insLib/RedService.dart` transforma datos JSON con `map`.
`lib/insLib/ColaPeticiones.dart` usa una función de ordenación para prioridades.

## Revisión del servidor

`docs/revisor_servidor.toml` contiene la definición del revisor de servidor.
Puede instalarse como agente personalizado en la configuración local de Codex.
La revisión y sus hallazgos se registran en `IA.md`. Las pruebas de webhook con
eventos simulados se ejecutan con
`.\functions\venv\Scripts\python.exe scripts/prueba_webhook.py`.

Para el canal en tiempo real ejecuta `dart run bin/servidor_websocket.dart` y,
en otra terminal, `dart run scripts/prueba_websocket.dart`. La prueba conecta
dos clientes, comprueba el mensaje recibido por ambos y vuelve a conectar uno.
Para comprobar la reconexión automática de Flutter, abre Canal WebSocket,
detén el servidor con Ctrl+C y arráncalo de nuevo.

En Stripe Sandbox, usa `4242 4242 4242 4242` para el pago aceptado. Verifica
`[200] POST` en el listener, `PagosPrueba`, `Avisos` y el aviso en Android.
Al tocarlo se abre la pantalla del pago. Para el rechazo usa
`4000 0000 0000 0002` y comprueba que no se crea un pago con estado `pagado`.
Consulta https://docs.stripe.com/testing para las tarjetas de prueba.

Las capturas del pago aceptado están en `docs/fase3_pago_firestore.png`,
`docs/fase3_aviso.png`, `docs/fase3_pago_notificacion.png` y
`docs/fase3_pago_abierto.png`. El rechazo en PaymentSheet está en
`docs/fase3_pago_rechazado.png`. Las de reconexión están en
`docs/fase3_ws_desconectado.png` y `docs/fase3_ws_reconectado.png`.
