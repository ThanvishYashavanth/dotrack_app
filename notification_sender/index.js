
const { initializeApp, cert } = require('firebase-admin/app');
const { getMessaging } = require('firebase-admin/messaging');
const readline = require('readline');
const path = require('path');
const fs = require('fs');

/**
 * DoTrack Firebase Installation ID notification test tool.
 *
 * Development/test helper only.
 * Uses Firebase Installation IDs (FIDs), not legacy FCM tokens.
 *
 * Credentials:
 * 1. FIREBASE_SERVICE_ACCOUNT_JSON environment variable
 * 2. SERVICE_ACCOUNT_PATH environment variable
 * 3. Default: ./private/service-account.json
 */

function loadServiceAccount() {
  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;

  if (rawJson && rawJson.trim()) {
    try {
      return JSON.parse(rawJson);
    } catch {
      throw new Error(
        'FIREBASE_SERVICE_ACCOUNT_JSON contains invalid JSON.',
      );
    }
  }

  const filePath = path.resolve(
    process.env.SERVICE_ACCOUNT_PATH ||
      path.join(__dirname, 'private', 'service-account.json'),
  );

  if (!fs.existsSync(filePath)) {
    throw new Error(
      'Firebase service-account credentials were not found. ' +
      'Configure FIREBASE_SERVICE_ACCOUNT_JSON or SERVICE_ACCOUNT_PATH.',
    );
  }

  try {
    return JSON.parse(fs.readFileSync(filePath, 'utf8'));
  } catch {
    throw new Error('The Firebase service-account file contains invalid JSON.');
  }
}

const serviceAccount = loadServiceAccount();

if (!serviceAccount?.project_id) {
  throw new Error('The service-account project_id is missing.');
}

const app = initializeApp({
  credential: cert(serviceAccount),
  projectId: serviceAccount.project_id,
});

const messaging = getMessaging(app);

const rl = readline.createInterface({
  input: process.stdin,
  output: process.stdout,
});

function ask(question) {
  return new Promise((resolve) => {
    rl.question(question, (answer) => {
      resolve(answer.trim());
    });
  });
}

async function main() {
  try {
    console.log('\nDoTrack FID Push Notification Test');
    console.log('Firebase project:', serviceAccount.project_id);

    const fid = await ask('\nEnter your Firebase Installation ID: ');

    if (!fid) {
      throw new Error('A Firebase Installation ID is required.');
    }

    const title = await ask('Notification title: ');
    const body = await ask('Notification message: ');

    if (!title || !body) {
      throw new Error('Both title and message are required.');
    }

    const messageId = await messaging.send({
      fid,
      notification: {
        title,
        body,
      },
      data: {
        type: 'teacher_demo',
      },
      android: {
        priority: 'high',
      },
    });

    console.log('\nFirebase accepted the notification.');
    console.log('Message ID:', messageId);
    console.log('Acceptance does not guarantee immediate device delivery.');
  } catch (error) {
    console.error('\nNotification test failed:', error.message);
    process.exitCode = 1;
  } finally {
    rl.close();
    await app.delete();
  }
}

main();
