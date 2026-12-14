import { adminClient, env, json, secretsEqual } from "../_shared/http.ts";
import { fcmAccessToken } from "../_shared/fcm.ts";

// Push copy comes from public.push_payload: ids in, short words out. It
// never carries a phone number or message text, at most a first name
// ("New message from Priya"). It also applies notification_preferences and
// skips a message push while the receiver is active (last 2 minutes).

type PushCopy = {
  send?: boolean;
  reason?: string;
  user_id?: string;
  type?: string;
  title?: string;
  body?: string;
  link?: string;
  action?: string;
  action_label?: string;
};

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json({ ok: false, error: "method" }, 405);
  }
  const secret = env("PUSH_WEBHOOK_SECRET");
  const header = req.headers.get("x-homizi-push-secret") ?? "";
  if (!secretsEqual(secret, header)) {
    return json({ ok: false, error: "unauthorized" }, 401);
  }
  const accountRaw = env("FCM_SERVICE_ACCOUNT");
  if (!accountRaw) {
    return json({ ok: true, sent: false, reason: "unconfigured" });
  }
  const payload = await req.json();
  const notificationId = String(payload.notification_id ?? "");
  if (!notificationId) {
    return json({ ok: true, sent: false, reason: "ignored" });
  }
  let account: { client_email: string; private_key: string; project_id: string };
  try {
    account = JSON.parse(accountRaw);
  } catch {
    return json({ ok: true, sent: false, reason: "unconfigured" });
  }
  const admin = adminClient();
  const { data: copyRaw, error } = await admin.rpc("push_payload", {
    p_notification_id: notificationId,
  });
  const copy = (copyRaw ?? {}) as PushCopy;
  if (error || copy.send !== true || !copy.user_id || !copy.title) {
    return json({ ok: true, sent: false, reason: copy.reason ?? "ignored" });
  }
  const { data: tokens } = await admin
    .from("device_tokens")
    .select("token")
    .eq("user_id", copy.user_id);
  const rows = tokens ?? [];
  if (rows.length === 0) {
    return json({ ok: true, sent: false, reason: "no_tokens" });
  }
  const access = await fcmAccessToken(account);
  const base = env("PUSH_APP_URL") || "https://dippaun.github.io/homizi-app";
  const link = base.replace(/\/$/, "") + "/#" + (copy.link ?? "/notifications");
  const actions = copy.action && copy.action_label
    ? [{ action: copy.action, title: copy.action_label }]
    : undefined;
  let sent = 0;
  for (const row of rows) {
    const response = await fetch(
      `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${access}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: row.token,
            notification: { title: copy.title, body: copy.body ?? "" },
            data: {
              notification_id: notificationId,
              type: copy.type ?? "",
              link: copy.link ?? "",
              action: copy.action ?? "",
            },
            webpush: {
              fcm_options: { link },
              notification: actions ? { actions } : undefined,
            },
          },
        }),
      },
    );
    if (response.ok) {
      sent += 1;
    }
  }
  return json({ ok: true, sent: sent > 0, count: sent });
});
