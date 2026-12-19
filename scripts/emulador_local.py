"""Inicialización sin credenciales para pruebas contra Firestore local."""

import os
import sys
from pathlib import Path
from unittest.mock import patch

import firebase_admin
from firebase_admin import credentials
from google.auth.credentials import AnonymousCredentials


class CredencialEmulador(credentials.Base):
    def get_credential(self):
        return AnonymousCredentials()


def cargar_funciones():
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "functions"))
    os.environ["FIRESTORE_EMULATOR_HOST"] = "127.0.0.1:8080"
    os.environ["GCLOUD_PROJECT"] = "proyecto1-da500"
    inicializar = firebase_admin.initialize_app

    def inicializar_emulador():
        return inicializar(CredencialEmulador(), {"projectId": "proyecto1-da500"})

    with patch("firebase_admin.initialize_app", inicializar_emulador):
        import main
    return main
