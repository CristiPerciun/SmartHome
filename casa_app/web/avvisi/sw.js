// Gli avvisi sul telefono: il pezzetto dell'app che resta in ascolto anche quando è chiusa. casa-server (avvisi.py) manda
// titolo, testo e cosa aprire; gli iPhone recenti li mostrano anche da soli.
// Sta in una cartella sua: Flutter, quando parte, toglie i service worker della pagina, e con quello gli avvisi.
'use strict';

const app = new URL('../', self.location).href; // dove sta l'app: /SmartHome/ su GitHub Pages, /casa/ sul Raspberry

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

self.addEventListener('push', (event) => {
  let note = {};
  try {
    note = event.data.json().notification || {};
  } catch (e) {
    // un messaggio che non si legge: un avviso va mostrato lo stesso, se no il telefono li spegne
  }
  event.waitUntil(self.registration.showNotification(note.title || 'Casa', {
    body: note.body || "Apri l'app per vedere cosa succede.",
    lang: 'it',
    tag: note.tag || undefined,
    icon: new URL('icons/Icon-192.png', app).href,
    data: { url: note.navigate || app },
  }));
});

// Un tocco: se l'app è già aperta va avanti quella, sulla pagina giusta; se no si apre
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const wanted = (event.notification.data && event.notification.data.url) || app;
  const url = wanted.startsWith(app) ? wanted : app;
  event.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((windows) => {
    const open = windows.find((w) => w.url.startsWith(app));
    if (!open) return self.clients.openWindow(url);
    open.postMessage({ apri: new URL(url).searchParams.get('apri') || '' });
    return open.focus();
  }));
});
