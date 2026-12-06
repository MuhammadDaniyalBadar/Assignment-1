// Background worker for the dashboard: shows "new booking" alerts even when the page is closed or the phone is locked.
self.addEventListener('push', (e) => {
  let d = {};
  try { d = e.data.json(); } catch { d = { title: 'New booking', body: e.data ? e.data.text() : '' }; }
  e.waitUntil(self.registration.showNotification(d.title || 'New booking', {
    body: d.body || '', tag: d.tag, renotify: true, requireInteraction: true,
    icon: '/icon-192.png', badge: '/icon-192.png', vibrate: [300, 150, 300, 150, 300],
  }));
});
self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  e.waitUntil(clients.matchAll({ type: 'window', includeUncontrolled: true }).then((list) => {
    const open = list.find((c) => c.url.includes('/admin.html'));
    return open ? open.focus() : clients.openWindow('/admin.html');
  }));
});
