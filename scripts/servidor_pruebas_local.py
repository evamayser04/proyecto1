"""Ejecuta solo los dos contadores con un servidor HTTP local con hilos."""

from flask import Flask, request
from emulador_local import cargar_funciones

funciones = cargar_funciones()

app = Flask(__name__)
base = "/proyecto1-da500/us-central1"


@app.post(f"{base}/incrementar")
def con_transaccion():
    return funciones.incrementar(request)


@app.post(f"{base}/incrementar_sin_transaccion")
def sin_transaccion():
    return funciones.incrementar_sin_transaccion(request)


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5011, threaded=True, use_reloader=False)
