# Uso de herramientas de IA

## Fase 3: inicio del bloque de funciones

Codex ayudó a localizar la selección de elementos y propuso extraer la tarjeta
de la lista a `ElementoTile`. Se incorporó el tipo `SeleccionarElemento` y un
callback para abrir el detalle desde `HomeView`. La autora comprobó la lista y
el detalle en la aplicación. Se añadió al README la ubicación de estos recursos.
Queda integrar y documentar el procesamiento con `map`, `where`, `fold`, `sort`
y un cierre que capture estado.

Se utilizó asistencia de IA para revisar el enunciado de Fase 1b, explicar Flutter/Firebase y ayudar a desarrollar y documentar el modelo de elementos, las consultas de Firestore, el mapa, la ubicación, las fotografías y las reglas de seguridad.

La autora debe revisar el código, comprenderlo y comprobar personalmente el comportamiento en Android, navegador y Firebase antes de entregar. Las pruebas, capturas, despliegue de Hosting y configuración de Firebase se completan con la cuenta y dispositivos de la autora.

## Actividad UT02: isolates y comunicación con la red

### Uso de IA

- **Herramienta y finalidad:** ChatGPT/Codex para revisar el enunciado, proponer una API pública sin clave y ayudar a implementar el modelo JSON, las medidas de tiempo, el pool concurrente, la deduplicación de peticiones y la cola de prioridades.
- **Petición realizada:** «Actividad individual de la UT02 (isolates), sobre tu proyecto: peticiones HTTP a una API o a una Cloud Function, JSON, peticiones concurrentes, llamadas duplicadas y prioridades. Todo gratuito: la Cloud Function en el emulador de Firebase, o una API pública sin clave. Qué se entrega: el enlace a la rama o a la petición de cambios del repositorio del proyecto en el cuadro de texto, y el informe en PDF (máximo tres páginas). El repositorio lleva el fichero IA.md en la raíz.»
- **Respuesta y resultado:** se eligió JSONPlaceholder y se generaron borradores de `FotoRemota`, `RedService`, `ColaPeticiones` y `RedView`. El servicio separa el tiempo HTTP del parseo JSON, ofrece `Isolate.run`, limita las descargas a K trabajadores, registra reintentos y comparte peticiones idénticas mientras siguen en curso. La cola guarda trazas en memoria de aplicación para que la sincronización continúe al salir de la pantalla.
- **Cambios aceptados y motivo:** se añadieron esos componentes y el acceso a la pantalla desde `HomeView` para concentrar las demostraciones de UT02 en la aplicación existente. Se usan datos públicos de prueba, sin claves ni datos personales.
- **Estado de comprobación:** las medidas y trazas de Chrome están recogidas en `docs/ut02/trazas.md`. `Isolate.run` y el avance del event loop se probaron en Dart VM nativa de Windows con el decodificador del proyecto y JSON sintético. La interfaz Flutter nativa y salir de la pantalla durante el parseo no se pudieron comprobar: CMake no extrajo el SDK C++ de Firebase y el emulador Android estaba offline.
- **Pendiente/resuelto manualmente:** si queda tiempo, abrir la aplicación Flutter en un destino nativo y capturar la animación y el cierre de la pantalla durante el parseo; entregar el informe PDF y el enlace de la rama.

### Ampliación de pruebas UT02

- **Herramienta y finalidad:** ChatGPT/Codex, para completar el recuento repetido de llamadas duplicadas y evitar que la cola deje el trabajo de fondo sin atender.
- **Petición realizada:** «intentemoslo hacer rapidamente» y «lo que se puede hacer antes hagamoslo ya».
- **Respuesta y resultado:** se añadió una comparación de 100 rondas por modo (sin protección y compartiendo el `Future`) y una regla que atiende una tarea de fondo tras un máximo de tres tareas de usuario consecutivas.
- **Cambios aceptados y motivo:** se añadieron dos botones de demostración en `RedView`, manteniendo la estructura existente. La cola conserva prioridad de usuario y añade un límite de espera para el fondo.
- **Estado de comprobación:** análisis estático sin errores; quedan avisos informativos preexistentes. En Chrome se ejecutaron 100 rondas (200 HTTP sin protección y 100 compartidas) y la prueba de equidad (diez tareas de usuario y tres de fondo; las tareas terminaron con HTTP 200). Se validó `Isolate.run` en Dart VM de Windows con 5000 registros sintéticos; la prueba visual en la app Flutter nativa sigue pendiente.

### Validación nativa de Isolate.run

- **Herramienta y finalidad:** ChatGPT/Codex para ejecutar el decodificador del proyecto en Dart VM nativa sin compilar la aplicación completa.
- **Petición realizada:** «vamos a intentarlo».
- **Respuesta y resultado:** se ejecutó `decodificarFotos` mediante `Isolate.run` con 5000 registros JSON sintéticos; devolvió 5000 objetos en 65 ms y el temporizador del isolate principal registró 7 pulsos.
- **Cambios aceptados y motivo:** no se modificó el código de la aplicación para esta prueba; se usó un script temporal de verificación que se retiró después.
- **Límite:** esto valida el isolate nativo y el event loop de Dart, pero no la animación visual Flutter ni cerrar la pantalla mientras el isolate trabaja. La compilación Flutter falló al extraer el SDK C++ de Firebase.

## Fase 3: servicios y verificacion

- **Herramienta y finalidad:** Codex ayudo a revisar la navegacion de avisos, la redireccion de Checkout y las pruebas locales.
- **Peticion realizada:** "hazlo tu solo cambia lo que pide" y "vale vamos a terminarlo para media hora".
- **Resultado:** se incorporo la pantalla de pago al tocar el aviso, una pagina de retorno local y un aviso en primer plano. Se prepararon las pruebas de servicios, concurrencia y dos clientes WebSocket, junto con la guia de arquitectura.
- **Limites:** las pruebas de Stripe y Android se realizan en Sandbox. El estado de las pruebas locales se registra con sus resultados reales; las credenciales se mantienen fuera del repositorio.

### Revisión del servidor

Codex revisó las funciones y dejó la definición reutilizable del revisor en
`docs/revisor_servidor.toml`. La revisión examinó entradas manipuladas y llamadas
simultáneas. La definición aún requiere instalarse en la configuración local de
Codex para ejecutarla como agente independiente.

- `salud` solo devuelve el estado. `resultado_checkout` muestra una página
  informativa y nunca confirma pagos.
- Los contadores sin autenticación se limitan al emulador. La prueba de 50
  llamadas mostró contención. Se añadió un bloqueo por instancia y reintentos
  con espera aleatoria. La transacción sigue protegiendo entre instancias.
- `crear_checkout` exige autenticación y fija importe y moneda en el servidor.
  El webhook comprueba firma, modo de prueba, origen e importe. La transacción
  evita repetir un mismo ID de evento. `PagosProcesados` registra también el
  ID de sesión o intento para evitar duplicados de eventos distintos.
- `registrar_elemento` usa el ID del documento para la auditoría. Las reglas
  validan propietario y edad. `resumen_diario` recorre los elementos y su coste
  crece con la colección.
- `enviar_aviso` dirige el mensaje al perfil. Un token caducado deja el aviso
  pendiente. Conviene limpiar tokens inválidos y gestionar reintentos de envío.

La prueba local con Flask y Firestore obtuvo 50 respuestas transaccionales,
50 incrementos y cero pérdidas. Sin transacción se perdieron 48 incrementos.
La ejecución directa con Firebase CLI tuvo fallos de carga. Las cinco pruebas
del webhook usan eventos simulados y finalizaron correctamente.

### Corrección y prueba de PaymentSheet

Stripe rechazó el parámetro `payment_method_types` al crear el intento.
Se cambió a `automatic_payment_methods`. Se verificó la creación y cancelación
de un PaymentIntent de prueba sin cobro. La autora comprobó el rechazo en
Android y aportó la captura `docs/fase3_pago_rechazado.png`.

En el pago aceptado, el webhook recibió un objeto Stripe que no admitía
`get`. Se convirtió el evento completo con `to_dict` y se ajustaron las
pruebas para usar objetos reales de la biblioteca. Se recuperó el evento de
Stripe Sandbox y se reenviaron sus datos al emulador local. El webhook respondió
HTTP 200 y el aviso quedó en Firestore con estado `enviado`.
### Verificación de FCM web en Chrome

Se probó el registro web con VAPID desde Chrome normal servido en localhost.
El navegador recibió la notificación de prueba de Firebase tras actualizar el
token de destino. Las capturas de activación y recepción se incluyen en el PDF.
La app muestra también los avisos web recibidos en primer plano.
