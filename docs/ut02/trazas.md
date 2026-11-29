# Evidencias y trazas reales de UT02

Las pruebas HTTP, JSON normal, concurrencia y cola se realizaron en Chrome el
29/11/2026. Los tiempos dependen de la red y del equipo. La prueba nativa de
Isolate.run se realizó el 30/11/2026 en Dart VM de Windows.

## Descarga HTTP y conversión JSON

| Modo | Fotos | HTTP | Conversión JSON | Peticiones |
| --- | ---: | ---: | ---: | ---: |
| JSON normal (Chrome) | 5000 | 249 ms | 15 ms | 1 |
| Isolate.run, Dart VM Windows | 5000 registros sintéticos | — | 65 ms | — |

`await` espera la operación de red, que es I/O. `Isolate.run` se usa para el
parseo JSON, que consume CPU. La medición nativa valida el decodificador del
proyecto con datos sintéticos, no la descarga HTTP de Chrome.

## Comprobación nativa de Isolate.run

Se ejecutó `decodificarFotos`, la misma función que usa `RedService`, dentro de
`Isolate.run` en Dart VM nativa de Windows. El JSON sintético contenía 5000
registros. La llamada devolvió 5000 fotos en 65 ms y un temporizador de 1 ms en
el isolate principal registró 7 pulsos durante el parseo. `Isolate.run` devolvió
el resultado y terminó el isolate de trabajo.

```text
Destino: Dart VM nativa de Windows
Fotos decodificadas: 5000
Parseo en Isolate.run: 65 ms
Pulsos del event loop principal durante el parseo: 7
Isolate.run terminó y devolvió el resultado.
```

Esto confirma la ejecución nativa y que el event loop de Dart pudo avanzar. No
demuestra una animación dentro de la ventana Flutter ni cerrar esa pantalla
durante el parseo. La compilación Flutter de Windows no generó la aplicación:
CMake no pudo extraer el SDK C++ de Firebase. Se borró la carpeta `build`
generada por ese intento y se recuperó espacio en disco.

## Pool concurrente de 20 álbumes

Cada álbum devolvió 50 fotos. Las cuatro ejecuciones tuvieron 20 respuestas
correctas, 0 fallidas y 1000 fotos.

| K | Tiempo total |
| ---: | ---: |
| 1 | 1536 ms |
| 4 | 503 ms |
| 8 | 292 ms |
| 16 | 340 ms |

K=16 fue algo más lento que K=8 en esta medición; el coste de más solicitudes
simultáneas y la latencia del servidor pueden impedir que aumentar K siempre
reduzca el tiempo.

Fragmento observado en K=8: las respuestas se intercalan mientras varias
tareas están activas, lo que muestra concurrencia:

```text
2026-11-29T22:37:39.814 id=album-19 estado=running intento=1
2026-11-29T22:37:39.816 id=album-13 estado=done status=200
2026-11-29T22:37:39.816 id=album-20 estado=queued
2026-11-29T22:37:39.816 id=album-20 estado=running intento=1
2026-11-29T22:37:39.817 id=album-12 estado=done status=200
2026-11-29T22:37:39.818 id=album-16 estado=done status=200
2026-11-29T22:37:39.819 id=album-14 estado=done status=200
2026-11-29T22:37:39.819 id=album-15 estado=done status=200
2026-11-29T22:37:39.898 id=album-17 estado=done status=200
2026-11-29T22:37:39.899 id=album-19 estado=done status=200
2026-11-29T22:37:39.899 id=album-18 estado=done status=200
2026-11-29T22:37:39.900 id=album-20 estado=done status=200
```

## Error provocado y reintentos

Se solicitó una ruta inexistente. El servicio recibió HTTP 404 tres veces y
esperó primero 250 ms y luego 500 ms.

```text
2026-11-29T22:41:54.928 id=fallo-controlado estado=running intento=1
2026-11-29T22:41:55.119 id=fallo-controlado estado=failed status=404
2026-11-29T22:41:55.119 id=fallo-controlado estado=retry esperaMs=250
2026-11-29T22:41:55.370 id=fallo-controlado estado=running intento=2
2026-11-29T22:41:55.443 id=fallo-controlado estado=failed status=404
2026-11-29T22:41:55.443 id=fallo-controlado estado=retry esperaMs=500
2026-11-29T22:41:55.952 id=fallo-controlado estado=running intento=3
2026-11-29T22:41:56.036 id=fallo-controlado estado=failed status=404
```

## Peticiones duplicadas

Las dos llamadas simultáneas al álbum 1 ejecutaron dos peticiones sin protección
y una al compartir el `Future` que ya estaba en curso.

| Prueba | Peticiones HTTP reales |
| --- | ---: |
| Sin protección | 2 |
| Petición compartida | 1 |

```text
2026-11-29T22:43:27.758 id=duplicado deduplicar=false peticionesEjecutadas=2
2026-11-29T22:44:00.540 id=duplicado deduplicar=true peticionesEjecutadas=1
```

La pantalla incorpora además una prueba de 100 rondas por modo. Para no
confundir rondas simultáneas del mismo recurso, cada ronda usa un álbum distinto
y se ejecutan lotes de cinco rondas. Ejecutada en Chrome el 29/11/2026, terminó
con 200 peticiones HTTP sin protección y 100 compartidas. La captura muestra el
avance 50/100 a 100/100 del modo compartido y el recuento final.

```text
2026-11-29T23:58:57.813 id=duplicados-100 rondasPorModo=100 peticionesSin=200 peticionesCompartidas=100
```

## Prioridad y sincronización al salir de la pantalla

La petición de usuario se encoló después de cinco tareas de fondo y, aun así,
se ejecutó primero. Luego se inició una sincronización de fondo, se cerró la
pantalla y las tareas `sync-*` terminaron con HTTP 200.

```text
2026-11-29T22:44:44.368 id=fondo-1 estado=queued prioridad=1
2026-11-29T22:44:44.368 id=fondo-2 estado=queued prioridad=1
2026-11-29T22:44:44.368 id=fondo-3 estado=queued prioridad=1
2026-11-29T22:44:44.368 id=fondo-4 estado=queued prioridad=1
2026-11-29T22:44:44.368 id=fondo-5 estado=queued prioridad=1
2026-11-29T22:44:44.368 id=usuario estado=queued prioridad=0
2026-11-29T22:44:44.369 id=usuario estado=running
2026-11-29T22:44:44.507 id=usuario estado=done status=200
2026-11-29T22:44:44.507 id=fondo-1 estado=running
2026-11-29T22:44:44.600 id=fondo-1 estado=done status=200
2026-11-29T22:44:44.600 id=fondo-2 estado=running
2026-11-29T22:44:44.775 id=fondo-2 estado=done status=200
2026-11-29T22:44:44.775 id=fondo-3 estado=running
2026-11-29T22:44:44.882 id=fondo-3 estado=done status=200
2026-11-29T22:44:44.882 id=fondo-4 estado=running
2026-11-29T22:44:44.972 id=fondo-4 estado=done status=200
2026-11-29T22:44:44.972 id=fondo-5 estado=running
2026-11-29T22:44:45.064 id=fondo-5 estado=done status=200
2026-11-29T22:45:39.636 id=sync-6 estado=queued prioridad=1
2026-11-29T22:45:39.636 id=sync-7 estado=queued prioridad=1
2026-11-29T22:45:39.636 id=sync-8 estado=queued prioridad=1
2026-11-29T22:45:39.636 id=sync-9 estado=queued prioridad=1
2026-11-29T22:45:39.636 id=sync-10 estado=queued prioridad=1
2026-11-29T22:45:39.636 id=sync-11 estado=queued prioridad=1
2026-11-29T22:45:39.636 id=sync-12 estado=queued prioridad=1
2026-11-29T22:45:39.636 id=sync-13 estado=queued prioridad=1
2026-11-29T22:45:39.636 id=sync-14 estado=queued prioridad=1
2026-11-29T22:45:39.636 id=sync-15 estado=queued prioridad=1
2026-11-29T22:45:39.639 id=sync-6 estado=running
2026-11-29T22:45:39.814 id=sync-6 estado=done status=200
2026-11-29T22:45:39.815 id=sync-7 estado=running
2026-11-29T22:45:39.917 id=sync-7 estado=done status=200
2026-11-29T22:45:39.917 id=sync-8 estado=running
2026-11-29T22:45:40.018 id=sync-8 estado=done status=200
2026-11-29T22:45:40.018 id=sync-9 estado=running
2026-11-29T22:45:40.105 id=sync-9 estado=done status=200
2026-11-29T22:45:40.105 id=sync-10 estado=running
2026-11-29T22:45:40.230 id=sync-10 estado=done status=200
2026-11-29T22:45:40.230 id=sync-11 estado=running
2026-11-29T22:45:40.314 id=sync-11 estado=done status=200
2026-11-29T22:45:40.314 id=sync-12 estado=running
2026-11-29T22:45:40.402 id=sync-12 estado=done status=200
2026-11-29T22:45:40.402 id=sync-13 estado=running
2026-11-29T22:45:40.463 id=sync-13 estado=done status=200
2026-11-29T22:45:40.463 id=sync-14 estado=running
2026-11-29T22:45:40.479 id=sync-14 estado=done status=200
2026-11-29T22:45:40.479 id=sync-15 estado=running
2026-11-29T22:45:40.497 id=sync-15 estado=done status=200
```

La cola deja pasar una petición de fondo tras un máximo de tres peticiones de
usuario consecutivas, mientras haya trabajo de fondo pendiente. La prueba en
Chrome el 29/11/2026 encoló diez trabajos de usuario y tres de fondo; los trabajos
observados finalizaron con HTTP 200. La regla evita la inanición mientras haya
trabajos de fondo en cola. La prioridad estricta sigue pudiendo retrasar el fondo
hasta tres trabajos de usuario por cada turno de fondo.

```text
2026-11-29T23:59:28.122 id=equidad-fondo-2 estado=running
2026-11-29T23:59:28.242 id=equidad-fondo-2 estado=done status=200
2026-11-29T23:59:28.242 id=equidad-usuario-22 estado=running
2026-11-29T23:59:28.398 id=equidad-usuario-22 estado=done status=200
2026-11-29T23:59:28.398 id=equidad-usuario-23 estado=running
2026-11-29T23:59:28.556 id=equidad-usuario-23 estado=done status=200
2026-11-29T23:59:28.557 id=equidad-usuario-24 estado=running
2026-11-29T23:59:28.572 id=equidad-usuario-24 estado=done status=200
2026-11-29T23:59:28.572 id=equidad-fondo-3 estado=running
2026-11-29T23:59:28.724 id=equidad-fondo-3 estado=done status=200
2026-11-29T23:59:28.725 id=equidad-usuario-25 estado=running
2026-11-29T23:59:28.740 id=equidad-usuario-25 estado=done status=200
```
