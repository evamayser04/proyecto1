"""Pruebas del webhook con eventos simulados y sin llamadas externas."""

import unittest
from types import SimpleNamespace
from unittest.mock import patch

from flask import Flask, request
import stripe
from emulador_local import cargar_funciones

funciones = cargar_funciones()
app = Flask(__name__)
app.add_url_rule("/webhook", view_func=lambda: funciones.stripe_webhook(request),
                 methods=["POST"])


class PruebasWebhook(unittest.TestCase):
    def setUp(self):
        self.cliente = app.test_client()
        self.secreto = patch.object(
            funciones, "STRIPE_WEBHOOK_SECRET", SimpleNamespace(value="prueba")
        )
        self.secreto.start()
        self.addCleanup(self.secreto.stop)

    def enviar(self, evento):
        recurso = stripe.Event.construct_from(evento, "sk_test_simulado")
        with patch.object(funciones.stripe.Webhook, "construct_event", return_value=recurso):
            return self.cliente.post("/webhook", data=b"{}")

    def test_firma_invalida(self):
        with patch.object(funciones.stripe.Webhook, "construct_event", side_effect=ValueError):
            self.assertEqual(self.cliente.post("/webhook").status_code, 400)

    def test_modo_real_rechazado(self):
        self.assertEqual(self.enviar({"livemode": True}).status_code, 400)

    def test_intento_ajeno_ignorado(self):
        evento = {"livemode": False, "type": "payment_intent.succeeded",
                  "data": {"object": {"metadata": {}}}}
        self.assertEqual(self.enviar(evento).status_code, 200)

    def test_importe_incorrecto(self):
        evento = {"livemode": False, "type": "payment_intent.succeeded",
                  "data": {"object": {"metadata": {"origen": "proyecto1_android",
                                                  "uid": "usuario"},
                                      "amount_received": 100, "currency": "eur"}}}
        self.assertEqual(self.enviar(evento).status_code, 400)

    def test_pago_nativo_valido(self):
        evento = {"livemode": False, "type": "payment_intent.succeeded",
                  "id": "evt_prueba", "data": {"object": {
                      "id": "pi_prueba", "metadata": {"origen": "proyecto1_android",
                                                       "uid": "usuario"},
                      "amount_received": 500, "currency": "eur"}}}
        with patch.object(funciones.firestore, "client"), patch.object(
            funciones, "registrar_pago"
        ) as registrar:
            self.assertEqual(self.enviar(evento).status_code, 200)
            registrar.assert_called_once()


if __name__ == "__main__":
    unittest.main()
