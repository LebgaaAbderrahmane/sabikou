/**
 * سابقوا push sender.
 *
 * Cloudflare Worker on the free plan, triggered every minute. It reads the
 * `notifications` outbox written by group admins, resolves each target's FCM
 * tokens from `users/{uid}/devices`, sends through FCM HTTP v1, and closes the
 * outbox document.
 *
 * Secrets:
 *   SERVICE_ACCOUNT  the Firebase service-account JSON (as one string)
 * Variables:
 *   PROJECT_ID       sabikou-app
 */

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPES =
  'https://www.googleapis.com/auth/datastore ' +
  'https://www.googleapis.com/auth/firebase.messaging';

let cached = null;

function base64Url(bytes) {
  let binary = '';
  for (const byte of new Uint8Array(bytes)) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function pemToDer(pem) {
  const body = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, '')
    .replace(/-----END PRIVATE KEY-----/, '')
    .replace(/\s+/g, '');
  const binary = atob(body);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

async function accessToken(env) {
  const now = Math.floor(Date.now() / 1000);
  if (cached && cached.expires > now + 90) return cached.token;

  const account = JSON.parse(env.SERVICE_ACCOUNT);
  const header = base64Url(
    new TextEncoder().encode(JSON.stringify({ alg: 'RS256', typ: 'JWT' })),
  );
  const claims = base64Url(
    new TextEncoder().encode(
      JSON.stringify({
        iss: account.client_email,
        scope: SCOPES,
        aud: TOKEN_URL,
        iat: now,
        exp: now + 3600,
      }),
    ),
  );
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToDer(account.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );

  const response = await fetch(TOKEN_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${header}.${claims}.${base64Url(signature)}`,
    }),
  });
  if (!response.ok) {
    throw new Error(`token exchange failed: ${response.status}`);
  }
  const data = await response.json();
  cached = {
    token: data.access_token,
    expires: now + (data.expires_in ?? 3600),
  };
  return cached.token;
}

// The dashboard deploy path has no wrangler.toml, so the project id falls back
// to the only project this worker serves.
const projectId = (env) => env.PROJECT_ID || 'sabikou-app';

const base = (env) =>
  `https://firestore.googleapis.com/v1/projects/${projectId(env)}/databases/(default)/documents`;

async function queryPending(env, token) {
  const response = await fetch(`${base(env)}:runQuery`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      structuredQuery: {
        from: [{ collectionId: 'notifications' }],
        where: {
          fieldFilter: {
            field: { fieldPath: 'pending' },
            op: 'EQUAL',
            value: { booleanValue: true },
          },
        },
        limit: 50,
      },
    }),
  });
  if (!response.ok) throw new Error(`outbox read failed: ${response.status}`);
  const rows = await response.json();
  return rows
    .filter((row) => row.document)
    .map((row) => {
      const fields = row.document.fields ?? {};
      const due = fields.dueAt?.timestampValue;
      return {
        name: row.document.name,
        groupId: fields.groupId?.stringValue ?? '',
        type: fields.type?.stringValue ?? 'group',
        title: fields.title?.stringValue ?? 'سابقوا',
        body: fields.body?.stringValue ?? '',
        targets:
          fields.targetUids?.arrayValue?.values?.map((v) => v.stringValue) ??
          [],
        dueAt: due ? Date.parse(due) : 0,
      };
    });
}

async function devicesFor(env, token, uid) {
  const response = await fetch(`${base(env)}/users/${uid}/devices?pageSize=100`, {
    headers: { Authorization: `Bearer ${token}` },
  });
  if (!response.ok) return [];
  const data = await response.json();
  return (data.documents ?? [])
    .map((doc) => ({
      token: doc.fields?.token?.stringValue,
      name: doc.name,
    }))
    .filter((entry) => entry.token);
}

async function sendOne(env, token, fcmToken, message) {
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId(env)}/messages:send`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        message: {
          token: fcmToken,
          notification: { title: message.title, body: message.body },
          data: { groupId: message.groupId, type: message.type },
          android: {
            priority: 'high',
            notification: { channel_id: 'group_push' },
          },
        },
      }),
    },
  );
  return response;
}

async function closeOutbox(env, token, name, sentCount) {
  const url =
    `https://firestore.googleapis.com/v1/${name}` +
    '?updateMask.fieldPaths=pending' +
    '&updateMask.fieldPaths=sentAt' +
    '&updateMask.fieldPaths=sentCount';
  await fetch(url, {
    method: 'PATCH',
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      fields: {
        pending: { booleanValue: false },
        sentAt: { timestampValue: new Date().toISOString() },
        sentCount: { integerValue: String(sentCount) },
      },
    }),
  });
}

async function run(env) {
  const token = await accessToken(env);
  const now = Date.now();
  const pending = (await queryPending(env, token)).filter(
    (item) => item.dueAt === 0 || item.dueAt <= now,
  );

  for (const item of pending) {
    let sent = 0;
    for (const uid of item.targets) {
      for (const device of await devicesFor(env, token, uid)) {
        try {
          const response = await sendOne(env, token, device.token, item);
          if (response.ok) {
            sent++;
          } else if (response.status === 404) {
            // Uninstalled or expired: drop the token so we stop trying.
            await fetch(`https://firestore.googleapis.com/v1/${device.name}`, {
              method: 'DELETE',
              headers: { Authorization: `Bearer ${token}` },
            });
          }
        } catch (error) {
          console.log(`send failed: ${error}`);
        }
      }
    }
    await closeOutbox(env, token, item.name, sent);
    console.log(`sent ${sent} for ${item.type} in ${item.groupId}`);
  }
}

export default {
  async scheduled(event, env, ctx) {
    ctx.waitUntil(
      run(env).catch((error) => console.log(`push run failed: ${error}`)),
    );
  },
  async fetch() {
    return new Response('sabikou push sender');
  },
};
