// web/firebase-messaging-sw.js

// Give the service worker access to Firebase Messaging.
// Note that you can only use Firebase Messaging here, other Firebase libraries
// are not available in the service worker.
importScripts('https://www.gstatic.com/firebasejs/9.23.0/firebase-app-compat.js'); // Use a recent stable version
importScripts('https://www.gstatic.com/firebasejs/9.23.0/firebase-messaging-compat.js');

// Initialize the Firebase app in the service worker by passing in
// your Firebase project's SENDER ID.
// TODO: REPLACE WITH YOUR WEB APP'S FIREBASE CONFIGURATION
const firebaseConfig = {
  apiKey: "AIzaSyCwWqr20UiYNrbkLSoWPJVHYSpbhGiYmgA", // From your firebase.dart (web section)
  authDomain: "flutter-pems.firebaseapp.com",    // From your firebase.dart (web section)
  projectId: "flutter-pems",                   // From your firebase.dart (web section)
  storageBucket: "flutter-pems.firebasestorage.app", // From your firebase.dart (web section)
  messagingSenderId: "168805998773",          // From your firebase.dart (web section)
  appId: "1:168805998773:web:c7a7aad564d272894ddefc" // From your firebase.dart (web section)
  // measurementId is optional for messaging
};

firebase.initializeApp(firebaseConfig);

// Retrieve an instance of Firebase Messaging so that it can handle background messages.
const messaging = firebase.messaging();

messaging.onBackgroundMessage(function(payload) {
  console.log('[firebase-messaging-sw.js] Received background message ', payload);

  // Customize notification here
  const notificationTitle = payload.notification.title || 'New Message';
  const notificationOptions = {
    body: payload.notification.body || 'You have a new message.',
    icon: payload.notification.icon || '/icons/web-app-manifest-192x192.png' // Ensure you have an icon at this path (e.g., web/icons/Icon-192.png) or use a default
  };

  self.registration.showNotification(notificationTitle, notificationOptions);
});