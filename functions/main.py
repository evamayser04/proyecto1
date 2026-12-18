from firebase_functions import https_fn
from firebase_functions.options import set_global_options
from firebase_functions import firestore_fn
from firebase_admin import initialize_app, firestore
set_global_options(max_instances=3)

initialize_app()

@https_fn.on_request()
def salud(req: https_fn.Request) -> https_fn.Response:
    return https_fn.Response(
        '{"estado": "ok"}',
        status=200,
        mimetype="application/json",
    )

@firestore_fn.on_document_created(document="Elementos/{elementoId}")
def registrar_elemento(event: firestore_fn.Event) -> None:
    if event.data is None:
        return

    datos = event.data.to_dict() or {}
    elemento_id = event.params["elementoId"]

    # Guardamos un registro de la creación del elemento.
    db = firestore.client()
    db.collection("Auditoria").document(elemento_id).set({
        "elementoId": elemento_id,
        "nombre": datos.get("nombre", ""),
        "fecha": firestore.SERVER_TIMESTAMP,
    })