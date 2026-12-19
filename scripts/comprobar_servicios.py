"""Comprueba rutas locales sin crear pagos ni enviar notificaciones."""

import json
from urllib.error import HTTPError
from urllib.request import urlopen

BASE = "http://127.0.0.1:5001/proyecto1-da500/us-central1"


def comprobar(url, esperado):
    try:
        with urlopen(url, timeout=10) as respuesta:
            estado = respuesta.status
            cuerpo = respuesta.read().decode("utf-8")
    except HTTPError as error:
        estado, cuerpo = error.code, ""
    print(f"{url}: HTTP {estado}")
    if estado != esperado:
        raise RuntimeError(f"Se esperaba HTTP {esperado}")
    return cuerpo


if __name__ == "__main__":
    assert json.loads(comprobar(f"{BASE}/salud", 200))["estado"] == "ok"
    comprobar(f"{BASE}/resultado_checkout?estado=cancelado", 200)
    comprobar(f"{BASE}/stripe_webhook", 405)
