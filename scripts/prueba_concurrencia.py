import json
from concurrent.futures import ThreadPoolExecutor
from urllib.request import Request, urlopen
from urllib.error import HTTPError

BASE = "http://127.0.0.1:5001/proyecto1-da500/us-central1"
FIRESTORE = (
    "http://127.0.0.1:8080/v1/projects/proyecto1-da500"
    "/databases/(default)/documents/ContadoresPrueba"
)

PETICIONES = 50


def leer_contador(documento):
    req = Request(
        f"{FIRESTORE}/{documento}",
        headers={"Authorization": "Bearer owner"},
    )
    try:
        with urlopen(req, timeout=30) as respuesta:
            datos = json.load(respuesta)
            return int(datos["fields"]["valor"]["integerValue"])
    except HTTPError as error:
        if error.code == 404:
            return 0
        raise


def enviar_peticion(funcion):
    req = Request(
        f"{BASE}/{funcion}",
        data=b"{}",
        method="POST",
        headers={"Content-Type": "application/json"},
    )
    try:
        with urlopen(req, timeout=180) as respuesta:
            return json.load(respuesta)["valor"]
    except Exception as error:
        print(f"Error: {error}")
        return None


def probar(funcion, documento):
    inicial = leer_contador(documento)

    with ThreadPoolExecutor(max_workers=2) as pool:
        resultados = list(
            pool.map(enviar_peticion, [funcion] * PETICIONES)
        )

    final = leer_contador(documento)
    correctas = sum(valor is not None for valor in resultados)

    print(f"\nFunción: {funcion}")
    print(f"Peticiones: {PETICIONES}")
    print(f"Correctas: {correctas}")
    print(f"Fallidas: {PETICIONES - correctas}")
    print(f"Valor inicial: {inicial}")
    print(f"Valor final: {final}")
    print(f"Incrementos perdidos: {correctas - (final - inicial)}")


probar("incrementar", "actual")
probar("incrementar_sin_transaccion", "sin_transaccion")