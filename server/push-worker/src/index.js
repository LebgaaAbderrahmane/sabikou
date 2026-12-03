/**
 * سابقوا push sender.
 *
 * Cloudflare Worker on the free plan, triggered every minute. It does two
 * jobs:
 *
 * 1. Drains the `notifications` outbox written by the app: challenge and
 *    material announcements, plus weekly habit milestones. A milestone is
 *    rechecked here from the score documents, so a client cannot invent the
 *    count or the wording.
 * 2. At DIGEST_HOUR (Africa/Algiers) sends one evening digest per group
 *    listing the habits nobody completed today.
 *
 * Secrets:
 *   SERVICE_ACCOUNT  the Firebase service-account JSON (as one string)
 * Variables (optional):
 *   PROJECT_ID       sabikou-app
 *   DIGEST_HOUR      20, or -1 to turn the digest off
 */

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPES =
  'https://www.googleapis.com/auth/datastore ' +
  'https://www.googleapis.com/auth/firebase.messaging';

const DIGEST_TZ = 'Africa/Algiers';
const DIGEST_HOUR = 20;
const CHANNEL = 'group_push_v2';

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
  `https://firestore.googleapis.com/v1/projects/${projectId(env)}` +
  '/databases/(default)/documents';

function fieldStr(value, fallback = '') {
  return value?.stringValue ?? fallback;
}

function fieldInt(value, fallback = 0) {
  return value?.integerValue !== undefined
    ? Number(value.integerValue)
    : fallback;
}

function fieldArr(value) {
  return (value?.arrayValue?.values ?? []).map((item) =>
    item.stringValue !== undefined
      ? item.stringValue
      : Number(item.integerValue ?? 0),
  );
}

function habitFields(value) {
  return value?.mapValue?.fields ?? {};
}

async function fsGet(url, token) {
  const response = await fetch(url, {
    headers: { Authorization: `Bearer ${token}` },
  });
  if (response.status === 404) return null;
  if (!response.ok) throw new Error(`firestore get ${response.status}`);
  return response.json();
}

async function fsPatch(url, token, fields) {
  const response = await fetch(url, {
    method: 'PATCH',
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ fields }),
  });
  if (!response.ok) throw new Error(`firestore patch ${response.status}`);
  return response.json();
}

function isoFromDay(day) {
  return new Date(Date.UTC(1970, 0, 1) + day * 86400000)
    .toISOString()
    .slice(0, 10);
}

/** Local date/hour/weekday in the pilot's timezone. */
function localParts(now = new Date()) {
  const format = new Intl.DateTimeFormat('en-GB', {
    timeZone: DIGEST_TZ,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
    weekday: 'short',
  });
  const parts = {};
  for (const part of format.formatToParts(now)) {
    if (part.type !== 'literal') parts[part.type] = part.value;
  }
  const iso = `${parts.year}-${parts.month}-${parts.day}`;
  const [year, month, day] = iso.split('-').map(Number);
  const weekdays = { Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6, Sun: 7 };
  return {
    iso,
    hour: Number(parts.hour) % 24,
    minute: Number(parts.minute),
    weekday: weekdays[parts.weekday] ?? 1,
    dayNumber: Math.floor(Date.UTC(year, month - 1, day) / 86400000),
  };
}

function habitDueToday(habit, iso, weekday) {
  const frequency = fieldStr(habit.frequency, 'daily');
  // A weekly habit is not a "today" item; the digest only nudges daily and
  // weekday habits.
  if (frequency === 'weekly') return false;
  const from = fieldStr(habit.activeFrom, '');
  const to = fieldStr(habit.activeTo, '');
  if (from && iso < from) return false;
  if (to && iso > to) return false;
  if (frequency === 'weekdays') {
    return fieldArr(habit.weekdays).map(Number).includes(weekday);
  }
  return true;
}

function parseGroup(document) {
  const fields = document.fields ?? {};
  const habits = {};
  for (const [key, value] of Object.entries(habitFields(fields.habits))) {
    habits[key] = habitFields(value);
  }
  return {
    id: document.name.split('/').pop(),
    name: fieldStr(fields.name),
    memberIds: fieldArr(fields.memberIds),
    habits,
    createdBy: fieldStr(fields.createdBy),
    weekStartDay: fieldInt(fields.weekStartDay, 6),
  };
}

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
        groupId: fieldStr(fields.groupId),
        type: fieldStr(fields.type, 'group'),
        title: fieldStr(fields.title, 'سابقوا'),
        body: fieldStr(fields.body),
        targets: fieldArr(fields.targetUids),
        habitKey: fieldStr(fields.habitKey),
        weekStart: fieldInt(fields.weekStart),
        dedupeKey: fieldStr(fields.dedupeKey),
        dueAt: due ? Date.parse(due) : 0,
      };
    });
}

async function devicesFor(env, token, uid, cache) {
  if (cache?.has(uid)) return cache.get(uid);
  const data = await fsGet(
    `${base(env)}/users/${uid}/devices?pageSize=100`,
    token,
  );
  const list = (data?.documents ?? [])
    .map((document) => ({
      token: fieldStr(document.fields?.token),
      name: document.name,
    }))
    .filter((entry) => entry.token);
  cache?.set(uid, list);
  return list;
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
          data: {
            groupId: message.groupId ?? '',
            type: message.type ?? 'group',
          },
          android: {
            priority: 'high',
            notification: {
              channel_id: CHANNEL,
              sound: 'default',
            },
          },
        },
      }),
    },
  );
  return response;
}

async function deliver(env, token, uids, message, cache) {
  let sent = 0;
  for (const uid of uids) {
    const devices = await devicesFor(env, token, uid, cache);
    for (const device of devices) {
      try {
        const response = await sendOne(env, token, device.token, message);
        if (response.ok) {
          sent++;
        } else if (response.status === 404) {
          // Uninstalled or expired: drop the token so we stop trying.
          await fetch(`https://firestore.googleapis.com/v1/${device.name}`, {
            method: 'DELETE',
            headers: { Authorization: `Bearer ${token}` },
          });
        } else {
          console.log(`send failed ${response.status} for ${uid}`);
        }
      } catch (error) {
        console.log(`send threw: ${error}`);
      }
    }
  }
  return sent;
}

async function alreadySent(env, token, key) {
  const response = await fetch(
    `${base(env)}/push_sent/${encodeURIComponent(key)}`,
    { headers: { Authorization: `Bearer ${token}` } },
  );
  if (response.status === 404) return false;
  return response.ok;
}

async function markSent(env, token, key, fields) {
  await fsPatch(
    `${base(env)}/push_sent/${encodeURIComponent(key)}`,
    token,
    {
      ...fields,
      sentAt: { timestampValue: new Date().toISOString() },
    },
  );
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

async function handleMilestone(env, token, item, cache) {
  // Never trust the client's dedupe key or week: derive both from the group.
  const key = `habit_${item.groupId}_${item.habitKey}_${item.weekStart}`;
  if (await alreadySent(env, token, key)) return 0;
  if (!item.habitKey || !item.weekStart) return 0;

  const groupDocument = await fsGet(
    `${base(env)}/groups/${item.groupId}`,
    token,
  );
  if (!groupDocument) return 0;
  const group = parseGroup(groupDocument);
  const habit = group.habits[item.habitKey];
  if (!habit) return 0;

  const { dayNumber, weekday } = localParts();
  const currentWeekStart =
    dayNumber - ((weekday - group.weekStartDay + 7) % 7);
  if (item.weekStart !== currentWeekStart) return 0;

  const scores = await fsGet(
    `${base(env)}/groups/${item.groupId}/weeks/` +
      `${isoFromDay(item.weekStart)}/scores?pageSize=100`,
    token,
  );
  const completers = new Set();
  for (const document of scores?.documents ?? []) {
    const perHabit = document.fields?.perHabit?.mapValue?.fields ?? {};
    if (fieldInt(perHabit[item.habitKey]) > 0) {
      completers.add(document.name.split('/').pop());
    }
  }
  const count = completers.size;
  if (count < 3) return 0;

  const targets = group.memberIds.filter((uid) => !completers.has(uid));
  if (targets.length === 0) return 0;

  const label = count <= 10 ? `${count} أعضاء` : `${count} عضوًا`;
  const body =
    `في مجموعة ${group.name}: ${label} أنجزوا «` +
    `${fieldStr(habit.nameAr, item.habitKey)}» هذا الأسبوع. انضم إليهم!`;
  const sent = await deliver(
    env,
    token,
    targets,
    { title: group.name, body, groupId: item.groupId, type: 'habit_milestone' },
    cache,
  );
  await markSent(env, token, key, {
    groupId: { stringValue: item.groupId },
    type: { stringValue: 'habit_milestone' },
    habitKey: { stringValue: item.habitKey },
    weekStart: { integerValue: String(item.weekStart) },
    sentCount: { integerValue: String(sent) },
  });
  return sent;
}

async function daysFor(env, token, uids, iso) {
  const result = new Map();
  for (let index = 0; index < uids.length; index += 20) {
    const chunk = uids.slice(index, index + 20);
    const documents = chunk.map(
      (uid) =>
        `projects/${projectId(env)}/databases/(default)/documents/` +
        `users/${uid}/days/${iso}`,
    );
    const response = await fetch(`${base(env)}:batchGet`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ documents }),
    });
    if (!response.ok) {
      throw new Error(`day batch read failed: ${response.status}`);
    }
    const rows = await response.json();
    for (const row of rows ?? []) {
      if (!row.found) continue;
      const match = row.found.name.match(/\/users\/([^/]+)\/days\//);
      if (!match) continue;
      const habits = row.found.fields?.habits?.mapValue?.fields ?? {};
      result.set(
        match[1],
        new Set(
          Object.entries(habits)
            .filter(([, value]) => value.booleanValue === true)
            .map(([key]) => key),
        ),
      );
    }
  }
  return result;
}

async function maybeDigest(env, token) {
  const configured = Number(env.DIGEST_HOUR ?? DIGEST_HOUR);
  if (!Number.isFinite(configured) || configured < 0) return;
  const parts = localParts();
  // Run once on the first cron after the configured hour. Deploying the worker
  // in the evening therefore sends that evening's digest instead of waiting a
  // whole day; one run marker keeps the per-minute cron from re-reading groups.
  if (parts.hour < configured) return;
  const runKey = `digest_run_${parts.iso}`;
  if (await alreadySent(env, token, runKey)) return;

  const groupsData = await fsGet(`${base(env)}/groups?pageSize=100`, token);
  const groups = (groupsData?.documents ?? [])
    .map(parseGroup)
    .filter(
      (group) =>
        group.memberIds.length >= 2 && Object.keys(group.habits).length > 0,
    );
  if (groups.length === 0) {
    await markSent(env, token, runKey, {
      type: { stringValue: 'digest_run' },
      sentCount: { integerValue: '0' },
    });
    return;
  }

  const pending = [];
  for (const group of groups) {
    const key = `digest_${group.id}_${parts.iso}`;
    if (await alreadySent(env, token, key)) continue;
    group.digestKey = key;
    pending.push(group);
  }
  if (pending.length === 0) {
    await markSent(env, token, runKey, {
      type: { stringValue: 'digest_run' },
      sentCount: { integerValue: '0' },
    });
    return;
  }

  const uids = [...new Set(pending.flatMap((group) => group.memberIds))];
  const days = await daysFor(env, token, uids, parts.iso);
  const cache = new Map();

  for (const group of pending) {
    const undone = [];
    for (const [key, habit] of Object.entries(group.habits)) {
      if (!habitDueToday(habit, parts.iso, parts.weekday)) continue;
      const anyone = group.memberIds.some((uid) =>
        days.get(uid)?.has(key),
      );
      if (!anyone) undone.push(fieldStr(habit.nameAr, key));
    }

    if (undone.length === 0) {
      await markSent(env, token, group.digestKey, {
        groupId: { stringValue: group.id },
        type: { stringValue: 'digest' },
        sentCount: { integerValue: '0' },
      });
      continue;
    }

    const names = undone.slice(0, 4).join('، ');
    const more = undone.length > 4 ? '، وغيرها' : '';
    const body = `لم ينجز أحد اليوم: ${names}${more}. كن الأول!`;
    const sent = await deliver(
      env,
      token,
      group.memberIds,
      { title: group.name, body, groupId: group.id, type: 'digest' },
      cache,
    );
    await markSent(env, token, group.digestKey, {
      groupId: { stringValue: group.id },
      type: { stringValue: 'digest' },
      sentCount: { integerValue: String(sent) },
    });
    console.log(`digest ${group.id}: ${sent} sent, ${undone.length} undone`);
  }

  await markSent(env, token, runKey, {
    type: { stringValue: 'digest_run' },
    sentCount: { integerValue: '0' },
  });
}

async function run(env) {
  const token = await accessToken(env);
  const now = Date.now();
  const pending = (await queryPending(env, token)).filter(
    (item) => item.dueAt === 0 || item.dueAt <= now,
  );
  const cache = new Map();

  for (const item of pending) {
    let sent = 0;
    try {
      if (item.type === 'habit_milestone') {
        sent = await handleMilestone(env, token, item, cache);
      } else {
        sent = await deliver(env, token, item.targets, item, cache);
      }
    } catch (error) {
      console.log(`outbox item failed: ${error}`);
    }
    await closeOutbox(env, token, item.name, sent);
    console.log(`sent ${sent} for ${item.type} in ${item.groupId}`);
  }

  try {
    await maybeDigest(env, token);
  } catch (error) {
    console.log(`digest failed: ${error}`);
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
