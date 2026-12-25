importScripts("https://www.gstatic.com/firebasejs/10.12.0/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/10.12.0/firebase-messaging-compat.js");

// Initialize Firebase in the Service Worker
firebase.initializeApp({
  apiKey: 'AIzaSyAQ-U_HVnf65LS0kfVDfJXtNrE2YRybkeE',
  appId: '1:504808116509:web:cb09fa27b172e221c091f4',
  messagingSenderId: '504808116509',
  projectId: 'dotshot-digital-attendance',
  authDomain: 'dotshot-digital-attendance.firebaseapp.com',
  storageBucket: 'dotshot-digital-attendance.firebasestorage.app',
});

const messaging = firebase.messaging();

// Background message handler for FCM
messaging.onBackgroundMessage((payload) => {
  console.log('[firebase-messaging-sw.js] Received background message ', payload);

  // Firebase displays notification payloads automatically in the background.
  if (payload.notification) {
    return;
  }

  const notificationTitle =
    payload.notification?.title ||
    payload.data?.title ||
    'DOTSHOT Admin Notification';

  const notificationOptions = {
    body:
      payload.notification?.body ||
      payload.data?.message ||
      payload.data?.description ||
      payload.data?.body ||
      '',
    icon: '/favicon.png',
    badge: '/favicon.png',
    tag: payload.data?.notificationId || payload.data?.type || 'admin_alert',
    data: payload.data || {},
  };

  return self.registration.showNotification(notificationTitle, notificationOptions);
});

// Handle notification click to focus or open Admin Panel
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const targetPage = event.notification.data?.targetPage || 'notifications';

  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then((clientList) => {
      for (const client of clientList) {
        if (client.url && new URL(client.url).origin === self.location.origin) {
          const targetUrl = new URL(client.url);
          targetUrl.searchParams.set('targetPage', targetPage);
          return client.navigate(targetUrl.href).then((navigatedClient) => {
            return (navigatedClient || client).focus();
          });
        }
      }
      if (clients.openWindow) {
        const targetUrl = new URL(self.registration.scope);
        targetUrl.searchParams.set('targetPage', targetPage);
        return clients.openWindow(targetUrl.href);
      }
    })
  );
});
