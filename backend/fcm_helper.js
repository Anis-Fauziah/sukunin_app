const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

let serviceAccountPath = path.join(__dirname, 'serviceAccountKey.json');
if (!fs.existsSync(serviceAccountPath)) {
    serviceAccountPath = path.join(__dirname, 'serviceAccountKey.json.json');
}
let isInitialized = false;

if (fs.existsSync(serviceAccountPath)) {
    try {
        const serviceAccount = require(serviceAccountPath);
        admin.initializeApp({
            credential: admin.credential.cert(serviceAccount)
        });
        isInitialized = true;
        console.log('FCM: Firebase Admin initialized successfully using serviceAccountKey.json');
    } catch (err) {
        console.error('FCM: Failed to initialize Firebase Admin:', err.message);
    }
} else {
    console.warn('FCM: serviceAccountKey.json not found. Notifications will not be sent via Firebase.');
}

/**
 * Sends a push notification to a specific FCM token.
 * @param {string} fcmToken - The target device token.
 * @param {string} title - The notification title.
 * @param {string} body - The notification body.
 * @param {object} [data] - Optional payload data.
 * @returns {Promise<string|null>}
 */
async function sendNotification(fcmToken, title, body, data = {}) {
    if (!isInitialized) {
        console.warn('FCM: Cannot send notification, firebase-admin is not initialized.');
        return null;
    }

    if (!fcmToken) {
        console.warn('FCM: Token is empty or null. Skipping sending.');
        return null;
    }

    const message = {
        notification: {
            title: title,
            body: body
        },
        // Ensure all values in data are strings as required by Firebase
        data: Object.keys(data).reduce((acc, key) => {
            acc[key] = String(data[key]);
            return acc;
        }, {}),
        android: {
            priority: 'high',
            notification: {
                channelId: 'sukunin_high_importance_channel',
                clickAction: 'FLUTTER_NOTIFICATION_CLICK',
                sound: 'default'
            }
        },
        apns: {
            payload: {
                aps: {
                    sound: 'default',
                    badge: 1
                }
            }
        },
        token: fcmToken
    };

    try {
        const response = await admin.messaging().send(message);
        console.log('FCM: Notification sent successfully:', response);
        return response;
    } catch (error) {
        console.error('FCM: Error sending notification:', error.message);
        throw error;
    }
}

module.exports = {
    sendNotification,
    admin
};
