// Service worker mínimo para Web Push de miturno.
//
// Se registra solo cuando el usuario activa los avisos desde el modal de
// web/index.html. No interfiere con el service worker de Flutter: únicamente
// atiende los eventos push y notificationclick.

self.addEventListener('push', function (event) {
  var data = { title: 'miturno', body: 'Tienes un aviso de turno.' };
  if (event.data) {
    try {
      var parsed = event.data.json();
      if (parsed && typeof parsed === 'object') {
        data.title = parsed.title || data.title;
        data.body = parsed.body || data.body;
      }
    } catch (error) {
      // Si el payload no es JSON se usa el aviso por defecto.
      data.body = event.data.text() || data.body;
    }
  }

  event.waitUntil(
    self.registration.showNotification(data.title, {
      body: data.body,
      icon: 'icons/Icon-192.png',
      badge: 'icons/Icon-192.png'
    })
  );
});

self.addEventListener('notificationclick', function (event) {
  event.notification.close();
  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (windowClients) {
      for (var i = 0; i < windowClients.length; i++) {
        var client = windowClients[i];
        if ('focus' in client) {
          return client.focus();
        }
      }
      if (clients.openWindow) {
        return clients.openWindow('./');
      }
    })
  );
});
