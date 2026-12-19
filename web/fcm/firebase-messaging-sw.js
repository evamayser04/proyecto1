// El registro usa un ámbito propio para convivir con el service worker de Flutter.
self.addEventListener('notificationclick', (event) => {
  const mensaje = event.notification.data?.FCM_MSG;
  const id = mensaje?.data?.pagoId;
  if (mensaje?.data?.tipo !== 'pago_confirmado' || !id) return;
  event.stopImmediatePropagation();
  event.notification.close();
  const destino = new URL('../', self.location.href);
  destino.searchParams.set('pagoId', id);
  event.waitUntil(clients.openWindow(destino.href));
});

importScripts('https://www.gstatic.com/firebasejs/11.10.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/11.10.0/firebase-messaging-compat.js');

const config = new URL(self.location.href).searchParams.get('config');
if (config) {
  firebase.initializeApp(JSON.parse(config));
  firebase.messaging();
}
