# Evidencias y trazas reales de UT02

Ejecución realizada en Chrome el 29/11/2026. Los tiempos dependen de la red y
del equipo; son los valores mostrados por esa ejecución. Chrome permite probar
HTTP, JSON, concurrencia y colas, pero no demuestra la ejecución en un isolate
nativo.

## Descarga HTTP y conversión JSON

| Modo | Fotos | HTTP | Conversión JSON | Peticiones |
| --- | ---: | ---: | ---: | ---: |
| JSON normal (Chrome) | 5000 | 249 ms | 15 ms | 1 |
| Isolate.run nativo | pendiente de probar en Windows o Android | — | — | — |

`await` espera la operación de red, que es I/O. `Isolate.run` se usa para el
parseo JSON, que consume CPU; la fila nativa queda pendiente porque la
compilación Windows se detuvo al agotarse el espacio en disco.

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
y se ejecutan lotes de cinco rondas. La traza final informa del total HTTP de
ambos modos. Esta prueba ampliada aún debe ejecutarse y sus cifras añadirse aquí.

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

Con prioridad estricta, una secuencia continua de peticiones de usuario puede
posponer indefinidamente el trabajo de fondo (inanición). Se cambió la cola:
ahora deja pasar una petición de fondo tras un máximo de tres peticiones de
usuario consecutivas, mientras haya trabajo de fondo pendiente. El botón
"Probar equidad de la cola" prepara diez solicitudes de usuario y tres de fondo
para observar la regla. Falta ejecutar esta demostración y pegar aquí la traza
real.
