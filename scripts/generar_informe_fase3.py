"""Genera el informe de la fase 3 con las capturas guardadas en docs."""

from pathlib import Path
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import Paragraph
from PIL import Image

RAIZ = Path(__file__).resolve().parents[1]
SALIDA = RAIZ / "output" / "pdf" / "fase3_el_servicio.pdf"
SALIDA.parent.mkdir(parents=True, exist_ok=True)
pdfmetrics.registerFont(TTFont("Arial", r"C:\Windows\Fonts\arial.ttf"))
pdfmetrics.registerFont(TTFont("ArialBold", r"C:\Windows\Fonts\arialbd.ttf"))
W, H = A4
c = canvas.Canvas(str(SALIDA), pagesize=A4)
c.setTitle("Fase 3 · El servicio")
azul = "#173452"
turquesa = "#087E83"
gris = "#425466"
fondo = "#EAF3F4"


def texto(x, y, contenido, tam=11, fuente="Arial", color=gris):
    c.setFillColor(colors.HexColor(color))
    c.setFont(fuente, tam)
    c.drawString(x, H - y, contenido)


def parrafo(x, y, ancho, contenido, tam=11):
    estilo = ParagraphStyle("p", fontName="Arial", fontSize=tam,
                           leading=tam * 1.4, textColor=colors.HexColor(gris))
    p = Paragraph(contenido, estilo)
    _, alto = p.wrap(ancho, H)
    p.drawOn(c, x, H - y - alto)
    return alto


def cabecera(numero, titulo):
    c.setFillColor(colors.HexColor(azul))
    c.rect(0, H - 90, W, 90, fill=1, stroke=0)
    texto(38, 29, "PROYECTO 1  /  FASE 3", 10, "ArialBold", "#91D6D1")
    texto(38, 63, titulo, 23, "ArialBold", "#FFFFFF")
    texto(38, 816, "El servicio · 2.º de DAM", 9)
    texto(W - 68, 816, f"{numero} / 5", 9)


def caja(x, y, ancho, alto, titulo, detalle):
    c.setFillColor(colors.HexColor(fondo))
    c.roundRect(x, H - y - alto, ancho, alto, 8, fill=1, stroke=0)
    texto(x + 10, y + 20, titulo, 11, "ArialBold", azul)
    texto(x + 10, y + 37, detalle, 9)


def imagen(nombre, x, y, ancho, alto):
    ruta = RAIZ / "docs" / nombre
    if nombre == "fase3_fcm_web_recibido.png":
        with Image.open(ruta) as captura:
            w, h = captura.size
            recorte = captura.crop((int(w * .115), int(h * .18),
                                    int(w * .885), int(h * .88)))
        img = ImageReader(recorte)
    else:
        img = ImageReader(str(ruta))
    iw, ih = img.getSize()
    escala = min(ancho / iw, alto / ih)
    w, h = iw * escala, ih * escala
    c.drawImage(img, x + (ancho - w) / 2, H - y - h,
                width=w, height=h, preserveAspectRatio=True)


cabecera(1, "Arquitectura del servicio")
parrafo(38, 110, 518, "Flutter consulta el tiempo por HTTPS, solicita pagos de prueba y recibe avisos dirigidos. Firebase ejecuta las funciones y almacena los documentos. Un servidor Dart mantiene el canal WebSocket.")
texto(38, 174, "Modelos de comunicación", 16, "ArialBold", azul)
for y, origen, enlace, destino in [
    (190, "Flutter", "HTTPS  →", "Open-Meteo / Functions"),
    (210, "Functions / FCM", "Push  →", "Flutter"),
    (230, "Flutter", "WebSocket  ↔", "Servidor Dart"),
    (250, "Firestore", "Evento  →", "Functions"),
]:
    c.setFillColor(colors.HexColor(fondo))
    c.roundRect(38, H - y - 17, 518, 18, 4, fill=1, stroke=0)
    texto(48, y + 12, origen, 9, "ArialBold", azul)
    texto(215, y + 12, enlace, 9, "ArialBold", turquesa)
    texto(355, y + 12, destino, 9, "ArialBold", azul)
for y, titulo, detalle in [
    (290, "Petición-respuesta", "Flutter consulta Open-Meteo y llama a Functions para iniciar el pago. Conviene cuando se necesita una respuesta inmediata."),
    (370, "Push", "Functions envía un aviso mediante FCM al token del usuario. Conviene para informar aunque la aplicación esté cerrada."),
    (450, "WebSocket", "Flutter y el servidor Dart intercambian mensajes por un canal persistente. Conviene para actualizaciones en tiempo real."),
    (530, "Disparador", "Al crear un documento en Avisos, Firestore ejecuta enviar_aviso. Conviene para reaccionar a cambios guardados."),
]:
    texto(38, y, titulo, 13, "ArialBold", turquesa)
    parrafo(38, y + 9, 510, detalle)
texto(38, 634, "Decisiones del servidor", 15, "ArialBold", azul)
parrafo(38, 646, 518, "El webhook verifica la firma de Stripe y registra pago y aviso en una transacción. El contador también usa una transacción para evitar incrementos perdidos. Firestore permite actualizar documentos de forma atómica. Una base relacional ofrece relaciones y restricciones declarativas más directas.")
parrafo(38, 724, 518, "FaaS ejecuta funciones por eventos. Firebase integra Auth y Firestore; AWS Lambda y Supabase Edge Functions ofrecen ejecución gestionada con sus propias integraciones.", 10)
c.showPage()

cabecera(2, "Evidencias de pago y avisos")
for nombre, x, y, titulo in [
    ("fase3_pago_firestore.png", 38, 117, "1. Pago registrado en Firestore"),
    ("fase3_aviso.png", 307, 117, "2. Aviso registrado"),
]:
    texto(x, y, titulo, 11, "ArialBold", azul)
    imagen(nombre, x, y + 12, 249, 282)
for nombre, x, titulo in [
    ("fase3_pago_notificacion.png", 38, "3. Notificación Android"),
    ("fase3_pago_abierto.png", 214, "4. Aviso abierto"),
    ("fase3_pago_rechazado.png", 390, "5. Tarjeta rechazada"),
]:
    texto(x, 442, titulo, 10, "ArialBold", azul)
    imagen(nombre, x, 454, 166, 290)
parrafo(38, 765, 518, "Capturas del entorno de prueba. El estado enviado indica que FCM aceptó el mensaje.", 9)
c.showPage()

cabecera(3, "Pruebas y resultados")
texto(38, 119, "Concurrencia · 50 peticiones simultáneas", 15, "ArialBold", azul)
parrafo(38, 132, 518, "Prueba contra Firestore Emulator con los mismos manejadores Python servidos por Flask local con hilos. Cada grupo parte del valor indicado.", 10)
for x, t in [(38, "Operación"), (248, "Inicial"), (315, "Final"), (381, "Correctas"), (470, "Perdidas")]:
    texto(x, 189, t, 10, "ArialBold", turquesa)
for y, fila in [(211, ["Con transacción", "9", "59", "50", "0"]),
                (234, ["Sin transacción", "8", "10", "50", "48"])]:
    for x, t in zip([38, 248, 315, 381, 470], fila):
        texto(x, y, t, 11)
parrafo(38, 247, 518, "En la ejecución directa con Firebase CLI hubo errores de carga bajo concurrencia. El resultado completo está en docs/fase3_concurrencia_local.txt. El bloqueo reduce la contención dentro de una instancia y la transacción protege las escrituras entre instancias.", 10)
texto(38, 321, "Canal WebSocket", 15, "ArialBold", azul)
imagen("fase3_ws_desconectado.png", 38, 338, 249, 112)
imagen("fase3_ws_reconectado.png", 307, 338, 249, 112)
texto(38, 463, "Desconexión", 10, "ArialBold", turquesa)
texto(307, 463, "Reconexión", 10, "ArialBold", turquesa)
parrafo(38, 476, 518, "La prueba Dart conectó dos clientes, verificó la recepción del mismo mensaje y volvió a conectar uno. La ruta de salud respondió HTTP 200. El resumen programado se invocó manualmente contra el emulador.", 10)
texto(38, 547, "Reproducción", 15, "ArialBold", azul)
parrafo(38, 560, 518, "La guía docs/fase3_servicios.md contiene los comandos de Firebase, Stripe CLI, Flutter y WebSocket. El script scripts/prueba_concurrencia.py prueba los contadores. Los secretos se configuran localmente.", 10)
texto(38, 627, "Alcance de la verificación", 15, "ArialBold", azul)
parrafo(38, 640, 518, "Se verificaron pagos de prueba en Stripe Checkout y PaymentSheet. El pago nativo mostró rechazo y confirmación. Se corrigió la lectura del evento Stripe y se reenvió el evento al webhook local. Respondió HTTP 200 y Firestore registró el aviso como enviado.", 10)
parrafo(38, 724, 518, "FCM web se probó en Chrome con la clave VAPID. Firebase entregó la notificación de prueba al navegador. Las capturas figuran en la página siguiente.", 10)
c.showPage()
cabecera(4, "Confirmación del pago nativo")
parrafo(38, 112, 518, "Tras completar el pago de prueba en PaymentSheet, la aplicación mostró la confirmación y permitió abrir el detalle del pago.", 11)
texto(38, 180, "1. Confirmación en el detalle del elemento", 12, "ArialBold", azul)
texto(307, 180, "2. Pantalla del pago", 12, "ArialBold", azul)
imagen("fase3_pago_nativo_confirmado.png", 38, 195, 249, 550)
imagen("fase3_pago_nativo_detalle.png", 307, 195, 249, 550)
parrafo(38, 765, 518, "Capturas de Android proporcionadas durante la prueba.", 9)
c.showPage()
cabecera(5, "Notificaciones web con FCM")
parrafo(38, 112, 518, "La aplicación web registró el token del navegador en el perfil. Tras actualizar el token de destino en Firebase Console, Chrome mostró la notificación de prueba.", 11)
texto(38, 180, "1. Activación en la aplicación", 12, "ArialBold", azul)
imagen("fase3_fcm_web_activado.png", 38, 195, 518, 315)
texto(38, 540, "2. Notificación recibida en Chrome", 12, "ArialBold", azul)
imagen("fase3_fcm_web_recibido.png", 38, 555, 518, 180)
parrafo(38, 765, 518, "Prueba realizada en localhost con el servicio real de FCM.", 9)
c.showPage()
c.save()
print(SALIDA)
