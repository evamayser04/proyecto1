import time
import json
import os
import random
from threading import Lock
from google.api_core.exceptions import Aborted
import stripe
from firebase_functions.params import SecretParam

STRIPE_WEBHOOK_SECRET = SecretParam("STRIPE_WEBHOOK_SECRET")
STRIPE_SECRET_KEY = SecretParam("STRIPE_SECRET_KEY")
from firebase_functions import https_fn
from firebase_functions import firestore_fn
from firebase_functions import scheduler_fn
from firebase_functions.options import set_global_options
from firebase_admin import initialize_app, firestore
from firebase_admin import messaging

set_global_options(max_instances=3)
initialize_app()
_bloqueo_contador = Lock()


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


def pruebas_locales_habilitadas():
    return (
        os.environ.get("FUNCTIONS_EMULATOR") == "true"
        or os.environ.get("FIRESTORE_EMULATOR_HOST") == "127.0.0.1:8080"
    )


@https_fn.on_request()
def incrementar(req: https_fn.Request) -> https_fn.Response:
    if not pruebas_locales_habilitadas():
        return https_fn.Response("Solo pruebas locales", status=403)
    if req.method != "POST":
        return https_fn.Response("Método no permitido", status=405)

    db = firestore.client()
    referencia = db.collection("ContadoresPrueba").document("actual")
    # Reduce la contención entre hilos de esta instancia. La transacción
    # protege también frente a otras instancias del servidor.
    with _bloqueo_contador:
        for intento in range(12):
            try:
                valor = incrementar_contador(db.transaction(max_attempts=1), referencia)
                break
            except (Aborted, ValueError) as error:
                if isinstance(error, ValueError) and not isinstance(error.__cause__, Aborted):
                    raise
                if intento == 11:
                    return https_fn.Response("Contador ocupado", status=503)
                time.sleep(random.uniform(0.1, min(2.0, 0.3 * (intento + 1))))

    return https_fn.Response(
        json.dumps({"valor": valor}),
        status=200,
        mimetype="application/json",
    )


@https_fn.on_request()
def incrementar_sin_transaccion(req: https_fn.Request) -> https_fn.Response:
    if not pruebas_locales_habilitadas():
        return https_fn.Response("Solo pruebas locales", status=403)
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
@firestore.transactional
def registrar_pago(transaction, pago_ref, aviso_ref, dedup_ref, sesion, uid):
    pago = pago_ref.get(transaction=transaction)
    procesado = dedup_ref.get(transaction=transaction)

    # Stripe puede repetir un evento. Evitamos duplicarlo.
    if pago.exists or procesado.exists:
        return

    transaction.set(pago_ref, {
        "sesionId": sesion["id"],
        "estado": "pagado",
        "importe": sesion["amount_total"],
        "moneda": sesion["currency"],
        "uid": uid,
        "fecha": firestore.SERVER_TIMESTAMP,
    })

    transaction.set(aviso_ref, {
        "uid": uid,
        "tipo": "pago_confirmado",
        "pagoId": pago_ref.id,
        "estadoEnvio": "pendiente",
        "fecha": firestore.SERVER_TIMESTAMP,
    })
    transaction.set(dedup_ref, {"pagoId": pago_ref.id})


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

    if evento["type"] == "payment_intent.succeeded":
        intento = evento["data"]["object"]
        metadata = intento.get("metadata") or {}
        if metadata.get("origen") != "proyecto1_android":
            return https_fn.Response("OK", status=200)
        uid = metadata.get("uid")
        if not uid or intento.get("amount_received") != 500 or intento.get("currency") != "eur":
            return https_fn.Response("Pago de prueba inválido", status=400)
        db = firestore.client()
        evento_id = evento["id"]
        registrar_pago(
            db.transaction(),
            db.collection("PagosPrueba").document(evento_id),
            db.collection("Avisos").document(evento_id),
            db.collection("PagosProcesados").document(intento["id"]),
            {"id": intento["id"], "amount_total": intento["amount_received"],
             "currency": intento["currency"]},
            uid,
        )

    if evento["type"] == "checkout.session.completed":
        sesion = evento["data"]["object"]

        if (sesion.get("metadata") or {}).get("origen") != "proyecto1_checkout":
            return https_fn.Response("OK", status=200)

        if sesion["payment_status"] == "paid":
            uid = sesion.to_dict().get("client_reference_id")

            if not uid or sesion.get("amount_total") != 500 or sesion.get("currency") != "eur":
                return https_fn.Response("Pago de prueba inválido", status=400)

            db = firestore.client()
            evento_id = evento["id"]

            registrar_pago(
                db.transaction(),
                db.collection("PagosPrueba").document(evento_id),
                db.collection("Avisos").document(evento_id),
                db.collection("PagosProcesados").document(sesion["id"]),
                sesion,
                uid,
            )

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

    if (req.data or {}).get("plataforma") == "android_nativo":
        intento = stripe.PaymentIntent.create(
            api_key=clave,
            amount=500,
            currency="eur",
            automatic_payment_methods={"enabled": True},
            metadata={"uid": req.auth.uid, "origen": "proyecto1_android"},
        )
        return {"clientSecret": intento.client_secret}

    if os.environ.get("FUNCTIONS_EMULATOR") == "true":
        plataforma = (req.data or {}).get("plataforma")
        host = "10.0.2.2" if plataforma == "android" else "127.0.0.1"
        proyecto = os.environ.get("GCLOUD_PROJECT", "proyecto1-da500")
        base_resultado = (
            f"http://{host}:5001/{proyecto}/us-central1/resultado_checkout"
        )
    else:
        base_resultado = os.environ.get("CHECKOUT_RESULT_BASE_URL")
        if not base_resultado:
            raise https_fn.HttpsError(
                code=https_fn.FunctionsErrorCode.FAILED_PRECONDITION,
                message="Falta configurar la página de retorno del pago.",
            )

    sesion = stripe.checkout.Session.create(
        api_key=clave,
        mode="payment",
        client_reference_id=req.auth.uid,
        metadata={"origen": "proyecto1_checkout"},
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
        success_url=f"{base_resultado}?estado=finalizado",
        cancel_url=f"{base_resultado}?estado=cancelado",
    )

    return {"url": sesion.url}


@https_fn.on_request()
def resultado_checkout(req: https_fn.Request) -> https_fn.Response:
    cancelado = req.args.get("estado") == "cancelado"
    titulo = "Pago cancelado" if cancelado else "Checkout finalizado"
    mensaje = (
        "Puedes cerrar esta página y volver a la aplicación."
        if cancelado else
        "Vuelve a la aplicación y consulta la notificación de tu pago."
    )
    return https_fn.Response(
        f"<!doctype html><html lang='es'><meta charset='utf-8'>"
        f"<meta name='viewport' content='width=device-width, initial-scale=1'>"
        f"<title>{titulo}</title><body style='font-family:system-ui;"
        f"padding:2rem;text-align:center'><h1>{titulo}</h1><p>{mensaje}</p></body></html>",
        status=200,
        mimetype="text/html",
    )

@firestore_fn.on_document_created(document="Avisos/{avisoId}")
def enviar_aviso(event: firestore_fn.Event) -> None:
    if event.data is None:
        return

    aviso = event.data.to_dict() or {}
    referencia = event.data.reference
    uid = aviso.get("uid")

    if not uid:
        referencia.update({"estadoEnvio": "sin_usuario"})
        return

    perfil = firestore.client().collection("Perfiles").document(uid).get()
    token = (perfil.to_dict() or {}).get("fcmToken")

    if not token:
        referencia.update({"estadoEnvio": "pendiente_consola"})
        return

    mensaje = messaging.Message(
        notification=messaging.Notification(
            title="Pago confirmado",
            body="Tu pago de prueba se ha registrado.",
        ),
        data={
            "tipo": "pago_confirmado",
            "pagoId": str(aviso["pagoId"]),
        },
        token=token,
    )

    try:
        identificador = messaging.send(mensaje)
    except Exception as error:
        print(f"Error FCM: {type(error).__name__}")
        referencia.update({"estadoEnvio": "pendiente_consola"})
        return

    referencia.update({
        "estadoEnvio": "enviado",
        "mensajeId": identificador,
    })
