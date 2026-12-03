# سابقوا push sender

A Cloudflare Worker on the free plan. Every minute it reads the `notifications`
outbox in Firestore, sends the due entries through FCM HTTP v1, and closes
them. No billing account is needed.

It sends four things:

1. **New challenge** — the admin's app queues it.
2. **New material** — the admin's app queues it.
3. **Weekly habit milestone** — when a member becomes the third person to
   complete a habit this week, their app queues a `habit_milestone`. The Worker
   re-reads the week's score documents, verifies the count, writes the Arabic
   copy, and sends only to the members who have not done it. One message per
   habit per week (`push_sent` dedupe).
4. **Evening digest** — at 20:00 Africa/Algiers, one push per group listing up
   to four habits nobody completed today: «لم ينجز أحد اليوم: … كن الأول!».
   Groups with fewer than two members are skipped. Set `DIGEST_HOUR` to another
   hour, or `-1` to disable it.

All notifications use the `group_push_v2` Android channel: high importance with
sound and vibration. The old `group_push` channel is left untouched because
Android freezes a channel's settings after creation.

## What you need

1. **A Cloudflare account** (free).
2. **A Firebase service-account key**:
   Firebase console → Project settings → Service accounts → *Generate new
   private key*. Keep the JSON file private.
3. Cloud Messaging enabled in the Firebase project (it already is if the app
   receives notifications).

## Deploy with the CLI

Wrangler is Cloudflare's command-line tool (the equivalent of the Firebase
CLI). `npx wrangler login` opens a browser once to authorize it; it is not the
same as signing in to the website.

```bash
cd server/push-worker
npx wrangler login
npx wrangler secret put SERVICE_ACCOUNT   # paste the whole JSON on one line
npx wrangler deploy
```

`PROJECT_ID` is already `sabikou-app` in `wrangler.toml`.

## Deploy from the dashboard (no CLI)

1. Workers & Pages → Create → Worker, name it `sabikou-push`, Deploy.
2. Edit code, replace everything with `src/index.js`, Deploy.
3. Settings → Variables and Secrets → add a **secret** named `SERVICE_ACCOUNT`
   containing the Firebase JSON.
4. Settings → Trigger Events → Cron Triggers → add `* * * * *`.
5. Deploy, then use Workers Logs while creating a challenge from the app.

The project id defaults to `sabikou-app`, so no variable is needed.

The worker has no public route worth protecting: all the work happens on the
cron trigger. The `fetch` handler just answers `sabikou push sender`.

## Test

1. Install the app on a phone, allow notifications. A token document appears at
   `users/{uid}/devices/{token}`.
2. Before the worker is deployed, you can prove the client side by sending a
   test message from Firebase console → Messaging to that token.
3. With the worker deployed, create a challenge or a material as an admin. A
   document appears in `notifications`, and members receive it within a minute.
4. The worker marks `pending: false` and records `sentAt` / `sentCount`.

## Notes

- Free Workers have a small CPU budget per invocation. A handful of sends per
  minute is fine; if the group grows a lot, move the cron to every 5 minutes.
- Invalid or uninstalled tokens are deleted automatically on a 404 from FCM.
- Web push is not enabled yet: it needs a VAPID key and an installed PWA on
  iPhone. The worker is platform-agnostic and will send to web tokens once the
  client registers them.
