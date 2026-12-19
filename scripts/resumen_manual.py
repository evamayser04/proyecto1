"""Ejecuta la lógica del resumen contra el emulador local."""

from emulador_local import cargar_funciones
from firebase_admin import firestore

if __name__ == "__main__":
    # El decorador del planificador recibe una petición HTTP. Aquí se llama
    # a la función original con un evento simulado para probar su lógica.
    cargar_funciones().resumen_diario.__wrapped__(None)
    datos = firestore.client().collection("Resumenes").document("actual").get().to_dict()
    print(f"Resumen local: {datos['total']} elementos")
