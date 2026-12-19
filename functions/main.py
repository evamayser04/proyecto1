import time
import json
import stripe
from firebase_functions.params import SecretParam

STRIPE_WEBHOOK_SECRET = SecretParam("STRIPE_WEBHOOK_SECRET")
STRIPE_SECRET_KEY = SecretParam("STRIPE_SECRET_KEY")
from firebase_functions import https_fn
from firebase_functions import firestore_fn
from firebase_functions import scheduler_fn
from firebase_functions.options import set_global_options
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


@scheduler_fn.on_schedule(schedule="every day 00:00")
def resumen_diario(event: scheduler_fn.ScheduledEvent) -> None:
    db = firestore.client()
    total = sum(1 for _ in db.collection("Elementos").stream())

    # Guarda el total de elementos una vez al día.
    db.collection("Resumenes").document("actual").set({
        "total": total,
        "fecha": firestore.SERVER_TIMESTAMP,
    })


@firestore.transactional
def incrementar_contador(transaction, referencia):
    documento = referencia.get(transaction=transaction)
    actual = documento.get("valor") if documento.exists else 0
    nuevo = actual + 1

    transaction.set(referencia, {"valor": nuevo})
    return nuevo


@https_fn.on_request()
def incrementar(req: https_fn.Request) -> https_fn.Response:
    if req.method != "POST":
        return https_fn.Response("Método no permitido", status=405)

    db = firestore.client()
    referencia = db.collection("ContadoresPrueba").document("actual")
    transaction = db.transaction()
    valor = incrementar_contador(transaction, referencia)

    return https_fn.Response(
        json.dumps({"valor": valor}),
        status=200,
        mimetype="application/json",
    )


@https_fn.on_request()
def incrementar_sin_transaccion(req: https_fn.Request) -> https_fn.Response:
    if req.method != "POST":
        return https_fn.Response("Método no permitido", status=405)

    db = firestore.client()
    referencia = db.collection("ContadoresPrueba").document("sin_transaccion")
    documento = referencia.get()
    actual = documento.get("valor") if documento.exists else 0

    # Simula una demora para observar los conflictos concurrentes.
    time.sleep(0.05)
    nuevo = actual + 1
    referencia.set({"valor": nuevo})

    return https_fn.Response(
        json.dumps({"valor": nuevo}),
        status=200,
        mimetype="application/json",
    )
@https_fn.on_request(secrets=[STRIPE_WEBHOOK_SECRET])
def stripe_webhook(req: https_fn.Request) -> https_fn.Response:
    if req.method != "POST":
        return https_fn.Response("Método no permitido", status=405)

    firma = req.headers.get("Stripe-Signature", "")

    try:
        evento = stripe.Webhook.construct_event(
            req.get_data(),
            firma,
            STRIPE_WEBHOOK_SECRET.value,
        )
    except (ValueError, stripe.SignatureVerificationError):
        return https_fn.Response("Firma inválida", status=400)

    if evento["livemode"]:
        return https_fn.Response("Solo modo prueba", status=400)

    if evento["type"] == "checkout.session.completed":
        sesion = evento["data"]["object"]

        if sesion["payment_status"] == "paid":
            db = firestore.client()
            db.collection("PagosPrueba").document(evento["id"]).set({
                "sesionId": sesion["id"],
                "estado": "pagado",
                "importe": sesion["amount_total"],
                "moneda": sesion["currency"],
            })

    return https_fn.Response("OK", status=200)

@https_fn.on_call(secrets=[STRIPE_SECRET_KEY])
def crear_checkout(req: https_fn.CallableRequest):
    if req.auth is None:
        raise https_fn.HttpsError(
            code=https_fn.FunctionsErrorCode.UNAUTHENTICATED,
            message="Inicia sesión para pagar.",
        )

    clave = STRIPE_SECRET_KEY.value

    if not clave.startswith(("sk_test_", "rk_test_")):
        raise https_fn.HttpsError(
            code=https_fn.FunctionsErrorCode.FAILED_PRECONDITION,
            message="Solo se permiten pagos de prueba.",
        )

    sesion = stripe.checkout.Session.create(
        api_key=clave,
        mode="payment",
        client_reference_id=req.auth.uid,
        line_items=[{
            "price_data": {
                "currency": "eur",
                "unit_amount": 500,
                "product_data": {
                    "name": "Servicio de prueba Proyecto 1",
                },
            },
            "quantity": 1,
        }],
        success_url="http://localhost:8085/",
        cancel_url="http://localhost:8085/",
    )

    return {"url": sesion.url}