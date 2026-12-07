/* Firebase Messaging worker for Flutter web.
 * The web Firebase client configuration is read from the same `env` asset
 * loaded by the Flutter application; that configuration is public client data.
 */
importScripts(
  'https://www.gstatic.com/firebasejs/13.1.0/firebase-app-compat.js',
);
importScripts(
  'https://www.gstatic.com/firebasejs/13.1.0/firebase-messaging-compat.js',
);

function parseEnvFile(contents) {
  const values = {};

  for (const rawLine of contents.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;

    const separator = line.indexOf('=');
    if (separator < 1) continue;

    const key = line.slice(0, separator).trim();
    const value = line
      .slice(separator + 1)
      .trim()
      .replace(/^['"]|['"]$/g, '');
    values[key] = value;
  }

  return values;
}

async function initializeFirebaseMessaging() {
  const envUrl = new URL('assets/env', self.registration.scope);
  const response = await fetch(envUrl);
  if (!response.ok) {
    throw new Error('No se pudo cargar la configuración web de Firebase.');
  }

  const env = parseEnvFile(await response.text());
  const requiredKeys = [
    'FIREBASE_WEB_API_KEY',
    'FIREBASE_WEB_APP_ID',
    'FIREBASE_MESSAGING_SENDER_ID',
    'FIREBASE_PROJECT_ID',
    'FIREBASE_WEB_AUTH_DOMAIN',
  ];
  const missingKeys = requiredKeys.filter((key) => !env[key]);
  if (missingKeys.length > 0) {
    throw new Error(
      `Faltan variables de Firebase para Messaging: ${missingKeys.join(', ')}`,
    );
  }

  firebase.initializeApp({
    apiKey: env.FIREBASE_WEB_API_KEY,
    appId: env.FIREBASE_WEB_APP_ID,
    authDomain: env.FIREBASE_WEB_AUTH_DOMAIN,
    messagingSenderId: env.FIREBASE_MESSAGING_SENDER_ID,
    projectId: env.FIREBASE_PROJECT_ID,
    storageBucket: env.FIREBASE_STORAGE_BUCKET,
    measurementId: env.FIREBASE_WEB_MEASUREMENT_ID,
  });

  // Instantiating messaging installs Firebase's background message and
  // notification-click handlers. FCM notification payloads are displayed by
  // the browser while the Flutter page is in the background.
  firebase.messaging();
}

self.addEventListener('install', (event) => {
  event.waitUntil(initializeFirebaseMessaging());
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});
